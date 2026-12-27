import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/order_status.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/account/domain/open_order.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

Matcher _apiError(String code, {int? status}) => throwsA(
  isA<ApiException>()
      .having((e) => e.errorCode, 'errorCode', code)
      .having((e) => e.statusCode, 'statusCode', status ?? anything),
);

const _user = User(
  id: 42,
  name: 'Omar Ali',
  initials: 'OA',
  email: 'omar@example.com',
  phone: '+962791234567',
  phoneVerified: true,
  locale: 'ar',
  createdAt: null,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  group('MockAccountRepository', () {
    User? user;
    late MockAccountRepository repo;

    setUp(() {
      user = _user;
      final book = MockOrderBook(now: () => DateTime.utc(2026, 12, 16, 9));
      repo = MockAccountRepository(
        fixtures,
        MockOrdersRepository(fixtures, book, signedInPhone: () => user?.phone),
        signedInUser: () => user,
      );
    });

    group('updateProfile', () {
      test('changes the name and its initials', () async {
        final saved = await repo.updateProfile(name: ' Lina Haddad ');
        expect(saved.name, 'Lina Haddad');
        expect(saved.initials, 'LH');
        expect(saved.email, 'omar@example.com');
        expect(saved.id, 42);
        expect(saved.phone, '+962791234567');
      });

      test('changes the email with the current password', () async {
        final saved = await repo.updateProfile(
          email: 'new@example.com',
          currentPassword: 'secret-pass',
        );
        expect(saved.email, 'new@example.com');
      });

      test('the same email needs no password', () async {
        final saved = await repo.updateProfile(
          name: 'Omar',
          email: 'OMAR@example.com',
        );
        expect(saved.name, 'Omar');
      });

      test('a new email without the password fails validation', () async {
        await expectLater(
          repo.updateProfile(email: 'new@example.com'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'validation_failed')
                .having(
                  (e) => e.fieldError('current_password'),
                  'field',
                  isNotNull,
                ),
          ),
        );
      });

      test('a blank email removes it, with the current password', () async {
        await expectLater(
          repo.updateProfile(email: ''),
          throwsA(
            isA<ApiException>().having(
              (e) => e.fieldError('current_password'),
              'field',
              isNotNull,
            ),
          ),
        );
        final saved = await repo.updateProfile(
          email: ' ',
          currentPassword: 'secret-pass',
        );
        expect(saved.email, isNull);

        // With none, a blank email is no change; a new one is added.
        user = saved;
        expect((await repo.updateProfile(email: '')).email, isNull);
        final added = await repo.updateProfile(
          email: 'new@example.com',
          currentPassword: 'secret-pass',
        );
        expect(added.email, 'new@example.com');
      });

      test('a short name fails validation', () async {
        await expectLater(
          repo.updateProfile(name: 'O'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.fieldError('name'),
              'field',
              isNotNull,
            ),
          ),
        );
      });

      test('trigger inputs', () async {
        await expectLater(
          repo.updateProfile(
            email: 'new@example.com',
            currentPassword: 'wrong-pass',
          ),
          _apiError('wrong_password', status: 403),
        );
        await expectLater(
          repo.updateProfile(
            email: 'new@example.com',
            currentPassword: 'locked-pass',
          ),
          _apiError('too_many_attempts', status: 429),
        );
        await expectLater(
          repo.updateProfile(email: 'taken@example.com', currentPassword: 'x'),
          _apiError('email_taken', status: 409),
        );
      });
    });

    group('changePassword', () {
      test('succeeds', () async {
        await repo.changePassword(
          currentPassword: 'old-pass-1',
          password: 'new-pass-1',
        );
      });

      test('errors', () async {
        await expectLater(
          repo.changePassword(
            currentPassword: 'wrong-pass',
            password: 'new-pass-1',
          ),
          _apiError('wrong_password', status: 403),
        );
        await expectLater(
          repo.changePassword(
            currentPassword: 'locked-pass',
            password: 'new-pass-1',
          ),
          _apiError('too_many_attempts', status: 429),
        );
        await expectLater(
          repo.changePassword(
            currentPassword: 'same-pass-1',
            password: 'same-pass-1',
          ),
          _apiError('password_unchanged', status: 422),
        );
        await expectLater(
          repo.changePassword(currentPassword: 'old-pass-1', password: 'short'),
          _apiError('validation_failed', status: 422),
        );
      });
    });

    group('updateSettings', () {
      test('saves the locale', () async {
        final saved = await repo.updateSettings(locale: 'en');
        expect(saved.locale, 'en');
        expect(saved.name, 'Omar Ali');
      });

      test('an unknown locale fails validation', () async {
        await expectLater(
          repo.updateSettings(locale: 'fr'),
          _apiError('validation_failed'),
        );
      });
    });

    group('deleteAccount', () {
      test('is refused while the fixture orders are open', () async {
        try {
          await repo.deleteAccount(currentPassword: 'secret-pass');
          fail('expected account_has_open_orders');
        } on ApiException catch (e) {
          expect(e.errorCode, 'account_has_open_orders');
          expect(e.statusCode, 409);
          expect(e.message, isNotEmpty);
          expect(e.openOrders.map((o) => o.id), containsAll([1201, 1202]));
          expect(e.openOrders.map((o) => o.status).toSet(), {
            OrderStatus.awaitingPayment,
            OrderStatus.processing,
          });
        }
      });

      test('succeeds for an account without open orders', () async {
        user = _user.copyWith(phone: '+962790000006');
        await repo.deleteAccount(currentPassword: 'secret-pass');
      });

      test('the password is checked before the orders', () async {
        await expectLater(
          repo.deleteAccount(currentPassword: 'wrong-pass'),
          _apiError('wrong_password', status: 403),
        );
        await expectLater(
          repo.deleteAccount(currentPassword: 'locked-pass'),
          _apiError('too_many_attempts', status: 429),
        );
      });

      test('open-orders returns the fixture', () async {
        user = _user.copyWith(phone: '+962790000006');
        try {
          await repo.deleteAccount(currentPassword: 'open-orders');
          fail('expected account_has_open_orders');
        } on ApiException catch (e) {
          expect(e.errorCode, 'account_has_open_orders');
          expect(e.openOrders.single.orderNumber, 'JW-20261214-0050');
        }
      });
    });

    test('every method needs a session', () async {
      user = null;
      await expectLater(
        repo.updateProfile(name: 'Omar'),
        _apiError('unauthenticated', status: 401),
      );
      await expectLater(
        repo.changePassword(currentPassword: 'a', password: 'new-pass-1'),
        _apiError('unauthenticated'),
      );
      await expectLater(
        repo.updateSettings(locale: 'en'),
        _apiError('unauthenticated'),
      );
      await expectLater(
        repo.deleteAccount(currentPassword: 'a'),
        _apiError('unauthenticated'),
      );
    });

    test('a suspended account is refused', () async {
      user = _user.copyWith(phone: '+962790000009');
      await expectLater(
        repo.updateSettings(locale: 'en'),
        _apiError('account_suspended', status: 403),
      );
    });
  });

  group('OpenOrder', () {
    test('skips rows without an id or order number', () {
      const e = ApiException(
        errorCode: 'account_has_open_orders',
        data: {
          'open_orders': [
            {'id': 1, 'order_number': 'JW-1', 'status': 'processing'},
            {'id': 2},
            'junk',
            {'id': 3, 'order_number': 'JW-3', 'status': 'unknown'},
          ],
        },
      );
      expect(e.openOrders, const [
        OpenOrder(id: 1, orderNumber: 'JW-1', status: OrderStatus.processing),
        OpenOrder(id: 3, orderNumber: 'JW-3', status: null),
      ]);
      expect(const ApiException(errorCode: 'x').openOrders, isEmpty);
    });
  });

  group('DioAccountRepository', () {
    late FakeAdapter adapter;
    late DioAccountRepository repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = DioAccountRepository(
        createApiDio(
          baseUrl: 'https://api.test/api/v1/mobile',
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => '12|abc',
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    RequestOptions last() => adapter.requests.last;

    Map<String, dynamic> lastBody() {
      final data = last().data;
      return Map<String, dynamic>.from(
        data is String ? jsonDecode(data) as Map : data as Map,
      );
    }

    void expectCall(String method, String path) {
      expect(last().method, method);
      expect(last().uri.toString(), 'https://api.test/api/v1/mobile$path');
    }

    Future<void> replyError(String code) async {
      final fixture = await fixtures.load('errors/$code.json');
      adapter.reply(fixture['http_status'] as int, fixture['body'] as Object);
    }

    test('updateProfile sends only the given fields', () async {
      adapter.reply(200, await fixtures.load('profile.json'));
      final user = await repo.updateProfile(name: 'Omar Ali');
      expectCall('PATCH', '/profile');
      expect(lastBody(), {'name': 'Omar Ali'});
      expect(user.name, 'Omar Ali');
      expect(user.initials, 'OA');

      adapter.reply(200, await fixtures.load('profile.json'));
      await repo.updateProfile(
        email: 'omar@example.com',
        currentPassword: 'secret',
      );
      expect(lastBody(), {
        'email': 'omar@example.com',
        'current_password': 'secret',
      });
    });

    test('updateProfile removes the email with null, never blank', () async {
      adapter.reply(200, await fixtures.load('profile.json'));
      await repo.updateProfile(email: '', currentPassword: 'secret');
      expect(lastBody(), {'email': null, 'current_password': 'secret'});
    });

    test('updateProfile errors', () async {
      for (final (code, status) in const [
        ('wrong_password', 403),
        ('email_taken', 409),
        ('too_many_attempts', 429),
        ('validation_failed', 422),
      ]) {
        await replyError(code);
        await expectLater(
          repo.updateProfile(email: 'a@b.co', currentPassword: 'x'),
          _apiError(code, status: status),
        );
      }
    });

    test('changePassword sends the confirmation', () async {
      adapter.reply(200, await fixtures.load('empty_ok.json'));
      await repo.changePassword(
        currentPassword: 'old-pass-1',
        password: 'new-pass-1',
      );
      expectCall('PUT', '/profile/password');
      expect(lastBody(), {
        'current_password': 'old-pass-1',
        'password': 'new-pass-1',
        'password_confirmation': 'new-pass-1',
      });
    });

    test('changePassword errors', () async {
      for (final (code, status) in const [
        ('wrong_password', 403),
        ('password_unchanged', 422),
        ('too_many_attempts', 429),
        ('validation_failed', 422),
      ]) {
        await replyError(code);
        await expectLater(
          repo.changePassword(currentPassword: 'a', password: 'b'),
          _apiError(code, status: status),
        );
      }
    });

    test('updateSettings sends the locale', () async {
      adapter.reply(200, await fixtures.load('profile.json'));
      final user = await repo.updateSettings(locale: 'en');
      expectCall('PATCH', '/settings');
      expect(lastBody(), {'locale': 'en'});
      expect(user.id, 42);
    });

    test('updateSettings errors', () async {
      adapter.reply(422, errorBody('validation_failed'));
      await expectLater(
        repo.updateSettings(locale: 'fr'),
        _apiError('validation_failed', status: 422),
      );
    });

    test('deleteAccount posts the password', () async {
      adapter.reply(200, await fixtures.load('empty_ok.json'));
      await repo.deleteAccount(currentPassword: 'secret');
      expectCall('POST', '/account/delete');
      expect(lastBody(), {'current_password': 'secret'});
    });

    test('deleteAccount errors keep the open orders', () async {
      await replyError('account_has_open_orders');
      try {
        await repo.deleteAccount(currentPassword: 'secret');
        fail('expected account_has_open_orders');
      } on ApiException catch (e) {
        expect(e.statusCode, 409);
        expect(e.openOrders.single.id, 1201);
        expect(e.openOrders.single.status, OrderStatus.awaitingPayment);
      }
      for (final (code, status) in const [
        ('wrong_password', 403),
        ('too_many_attempts', 429),
      ]) {
        await replyError(code);
        await expectLater(
          repo.deleteAccount(currentPassword: 'x'),
          _apiError(code, status: status),
        );
      }
    });
  });
}
