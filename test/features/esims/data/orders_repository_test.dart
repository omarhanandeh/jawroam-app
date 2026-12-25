import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

Matcher _apiError(String code, {int? status}) => throwsA(
  isA<ApiException>()
      .having((e) => e.errorCode, 'errorCode', code)
      .having((e) => e.statusCode, 'statusCode', status ?? anything),
);

/// A new purchase's `Idempotency-Key`.
String newKey() => const Uuid().v4();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  group('MockOrdersRepository', () {
    late MockOrderBook book;
    String? phone;

    MockOrdersRepository repo({
      MockOrderProgression progression = MockOrderProgression.standard,
      MockFixtures? source,
    }) => MockOrdersRepository(
      source ?? fixtures,
      book,
      signedInPhone: () => phone,
      progression: progression,
    );

    MockCheckoutRepository checkout() =>
        MockCheckoutRepository(fixtures, book, signedInPhone: () => phone);

    setUp(() {
      phone = '+962791234567';
      book = MockOrderBook(now: () => DateTime.utc(2026, 12, 16, 9));
    });

    group('list', () {
      test('paginates the fixture orders, newest first', () async {
        final orders = repo();
        final page1 = await orders.list();
        expect(page1.items.map((o) => o.id), [1201, 1202, 1203, 1204, 1205]);
        expect(page1.pagination.page, 1);
        expect(page1.pagination.total, 11);
        expect(page1.pagination.hasMore, isTrue);

        // The agent order 1212 sits by its date, between the CliQ orders.
        final page2 = await orders.list(page: 2);
        expect(page2.items.map((o) => o.id), [1206, 1207, 1212, 1208, 1209]);
        expect(page2.pagination.hasMore, isTrue);
        expect(page2.items.map((o) => o.paymentMethod).toSet(), {
          OrderPaymentMethod.cliq,
          OrderPaymentMethod.agent,
        });
        final agent = page2.items.firstWhere((o) => o.id == 1212);
        expect(agent.cliq, isNull);

        final page3 = await orders.list(page: 3);
        expect(page3.items.map((o) => o.id), [1210]);
        expect(page3.pagination.hasMore, isFalse);
        expect(page3.pagination.nextPage, isNull);

        final page4 = await orders.list(page: 4);
        expect(page4.items, isEmpty);
        expect(page4.pagination.hasMore, isFalse);
      });

      test('filters by status', () async {
        final ready = await repo().list(status: OrderStatus.ready);
        expect(ready.items.map((o) => o.id), [1203, 1204]);
        expect(ready.pagination.total, 2);
        expect(ready.pagination.hasMore, isFalse);

        final awaiting = await repo().list(status: OrderStatus.awaitingPayment);
        expect(awaiting.items.map((o) => o.id), [1201]);
      });

      test('created orders come first', () async {
        final created = await checkout().createOrder(
          303,
          30,
          idempotencyKey: newKey(),
        );
        final page1 = await repo().list();
        expect(page1.items.first.id, created.id);
        expect(page1.items.first.status, OrderStatus.awaitingPayment);
        expect(page1.items, hasLength(MockOrdersRepository.pageSize));
        expect(page1.pagination.total, 12);

        final awaiting = await repo().list(status: OrderStatus.awaitingPayment);
        expect(awaiting.items.map((o) => o.id), [created.id, 1201]);
      });

      test('the empty-account phone has no orders', () async {
        phone = '0790000006';
        final page = await repo().list();
        expect(page.items, isEmpty);
        expect(page.pagination.total, 0);
        expect(page.pagination.hasMore, isFalse);
      });

      test('guests and suspended users are refused', () async {
        phone = null;
        await expectLater(
          repo().list(),
          _apiError(ApiErrorCode.unauthenticated, status: 401),
        );
        phone = '790000009';
        await expectLater(
          repo().get(1201),
          _apiError(ApiErrorCode.accountSuspended, status: 403),
        );
      });
    });

    group('get', () {
      test('returns each fixture by id', () async {
        for (final MapEntry(key: id, value: name)
            in MockOrdersRepository.fixtureById.entries) {
          final order = await repo().get(id);
          final expected = await fixtures.data(name, Order.fromOrderData);
          expect(order.id, id, reason: name);
          expect(order.status, expected.status);
        }
      });

      test('an unknown id is order_not_found', () async {
        await expectLater(
          repo().get(4242),
          _apiError('order_not_found', status: 404),
        );
      });

      test('fixture orders stay put by default', () async {
        final orders = repo(
          progression: const MockOrderProgression(callsPerStep: 1),
        );
        for (var i = 0; i < 5; i++) {
          expect((await orders.get(1201)).status, OrderStatus.awaitingPayment);
        }
      });

      test(
        'a created order moves to ready, then gets its install data',
        () async {
          final created = await checkout().createOrder(
            302,
            15,
            idempotencyKey: newKey(),
          );
          final orders = repo();
          final seen = <(OrderStatus, bool)>[];
          for (var i = 0; i < 8; i++) {
            final o = await orders.get(created.id);
            seen.add((o.status, o.installAvailable));
            expect(o.id, created.id);
            expect(o.price, created.price);
          }
          expect(seen, [
            (OrderStatus.awaitingPayment, false),
            (OrderStatus.awaitingPayment, false),
            (OrderStatus.processing, false),
            (OrderStatus.processing, false),
            (OrderStatus.ready, false),
            (OrderStatus.ready, false),
            (OrderStatus.ready, true),
            (OrderStatus.ready, true),
          ]);

          final ready = await orders.get(created.id);
          expect(ready.paidAt, isNotNull);
          expect(ready.cliq!.status, CliqStatus.approved);
          expect(ready.esim!.install.qrImageUrl, contains('${created.id}'));
          // The list shows the current state without counting a poll.
          final list = await orders.list();
          expect(list.items.first.status, OrderStatus.ready);
          expect(book.pollCount(created.id), 9);
        },
      );

      test('the book keeps the order as created', () async {
        final created = await checkout().createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        final orders = repo(
          progression: const MockOrderProgression(callsPerStep: 1),
        );
        for (var i = 0; i < 4; i++) {
          await orders.get(created.id);
        }
        expect(book.find(created.id)!['status'], 'awaiting_payment');
        expect(book.find(created.id)!['esim'], isNull);
      });

      test('fixtures can move too', () async {
        final orders = repo(
          progression: const MockOrderProgression(
            callsPerStep: 1,
            includeFixtures: true,
          ),
        );
        final statuses = [
          for (var i = 0; i < 4; i++) (await orders.get(1201)).status,
        ];
        expect(statuses, [
          OrderStatus.awaitingPayment,
          OrderStatus.processing,
          OrderStatus.ready,
          OrderStatus.ready,
        ]);
        // Orders that aren't awaiting payment never move.
        expect((await orders.get(1205)).status, OrderStatus.active);
      });

      test('a rejected order ends cancelled', () async {
        final created = await checkout().createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        final orders = repo(
          progression: const MockOrderProgression(
            callsPerStep: 1,
            outcome: MockOrderOutcome.rejected,
          ),
        );
        expect(
          (await orders.get(created.id)).status,
          OrderStatus.awaitingPayment,
        );
        final cancelled = await orders.get(created.id);
        expect(cancelled.status, OrderStatus.cancelled);
        expect(cancelled.cancelReason, CancelReason.rejected);
        expect(cancelled.cliq!.status, CliqStatus.rejected);
      });

      test('a failed order ends failed', () async {
        final created = await checkout().createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        final orders = repo(
          progression: const MockOrderProgression(
            callsPerStep: 1,
            outcome: MockOrderOutcome.failed,
          ),
        );
        final statuses = [
          for (var i = 0; i < 4; i++) (await orders.get(created.id)).status,
        ];
        expect(statuses, [
          OrderStatus.awaitingPayment,
          OrderStatus.processing,
          OrderStatus.failed,
          OrderStatus.failed,
        ]);
      });

      test('off keeps a created order awaiting payment', () async {
        final created = await checkout().createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        final orders = repo(progression: MockOrderProgression.off);
        for (var i = 0; i < 6; i++) {
          expect(
            (await orders.get(created.id)).status,
            OrderStatus.awaitingPayment,
          );
        }
      });

      test('a created order follows the current language', () async {
        var language = 'ar';
        final localised = MockFixtures(languageCode: () => language);
        final checkout = MockCheckoutRepository(
          localised,
          book,
          signedInPhone: () => phone,
        );
        final created = await checkout.createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        expect(created.package.destination!.name, 'تركيا');

        language = 'en';
        final orders = repo(source: localised);
        expect(
          (await orders.get(created.id)).package.destination!.name,
          'Turkey',
        );
        expect(
          (await orders.list()).items.first.package.destination!.name,
          'Turkey',
        );
      });
    });
  });

  group('MockOrdersRepository language', () {
    late MockOrderBook book;
    var language = 'ar';
    final localised = MockFixtures(languageCode: () => language);

    MockOrdersRepository repo() => MockOrdersRepository(
      localised,
      book,
      signedInPhone: () => '+962791234567',
      progression: MockOrderProgression.off,
    );

    setUp(() {
      language = 'ar';
      book = MockOrderBook(now: () => DateTime.utc(2026, 12, 16, 9));
    });

    /// A created order kept with the name [name], as the book has it.
    Future<int> keep(String code, String name) async {
      final body = await fixtures.load('orders_create.json');
      final order =
          (body['data'] as Map<String, dynamic>)['order']
              as Map<String, dynamic>;
      final id = book.nextId;
      order['id'] = id;
      ((order['package'] as Map<String, dynamic>)['destination']
            as Map<String, dynamic>)
        ..['code'] = code
        ..['name'] = name;
      book.add(order);
      return id;
    }

    test('a created order for any destination follows the language', () async {
      // Not one of the destination pages the checkout mock sells from.
      final id = await keep('AE', 'الإمارات العربية المتحدة');
      language = 'en';
      expect(
        (await repo().get(id)).package.destination!.name,
        'United Arab Emirates',
      );
      expect(
        (await repo().list()).items.first.package.destination!.name,
        'United Arab Emirates',
      );
    });

    test('an order created in English reads in Arabic later', () async {
      final id = await keep('SA', 'Saudi Arabia');
      expect((await repo().get(id)).package.destination!.name, 'السعودية');
      expect(
        (await repo().list()).items.first.package.destination!.name,
        'السعودية',
      );
    });

    test('every fixture order answers in English', () async {
      language = 'en';
      final arabic = RegExp('[\u0600-\u06FF]');
      for (final id in MockOrdersRepository.fixtureById.keys) {
        final name = (await repo().get(id)).package.destination?.name;
        expect(name, isNotNull, reason: '$id');
        expect(name, isNot(contains(arabic)), reason: '$id: $name');
      }
      for (final order in (await repo().list()).items) {
        expect(
          order.package.destination?.name,
          isNot(contains(arabic)),
          reason: '${order.id}',
        );
      }
    });

    test('an unknown code keeps its name', () async {
      final id = await keep('XX', 'مكان');
      language = 'en';
      expect((await repo().get(id)).package.destination!.name, 'مكان');
    });
  });

  group('DioOrdersRepository', () {
    late FakeAdapter adapter;
    late DioOrdersRepository repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = DioOrdersRepository(
        createApiDio(
          baseUrl: 'https://api.test/api/v1/mobile',
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => 'tkn',
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    RequestOptions last() => adapter.requests.last;

    test('GET /esims sends page, per_page and status', () async {
      adapter.reply(200, await fixtures.load('esims_list.json'));
      final page1 = await repo.list();
      expect(last().uri.path, '/api/v1/mobile/esims');
      expect(last().queryParameters, {'page': 1, 'per_page': 20});
      expect(page1.items, hasLength(6));
      expect(page1.pagination.hasMore, isTrue);

      adapter.reply(200, await fixtures.load('esims_list_page2.json'));
      final page2 = await repo.list(
        page: 2,
        perPage: 80,
        status: OrderStatus.awaitingPayment,
      );
      expect(last().queryParameters, {
        'page': 2,
        'per_page': 50,
        'status': 'awaiting_payment',
      });
      expect(page2.pagination.page, 2);

      adapter.reply(200, await fixtures.load('esims_empty.json'));
      expect((await repo.list()).items, isEmpty);
    });

    test('GET /esims/{id} parses every order fixture', () async {
      for (final MapEntry(key: id, value: name)
          in MockOrdersRepository.fixtureById.entries) {
        adapter.reply(200, await fixtures.load(name));
        final order = await repo.get(id);
        expect(last().uri.path, '/api/v1/mobile/esims/$id');
        expect(order.id, id);
      }
    });

    test('maps errors to ApiException', () async {
      final notFound = await fixtures.load('errors/order_not_found.json');
      adapter.reply(404, notFound['body'] as Object);
      await expectLater(
        repo.get(4242),
        _apiError('order_not_found', status: 404),
      );

      adapter.reply(503, errorBody('maintenance'));
      await expectLater(repo.list(), _apiError('maintenance'));

      adapter.fail(DioExceptionType.connectionTimeout);
      await expectLater(repo.get(1), _apiError(ApiErrorCode.networkError));
    });
  });

  test('the provider picks the implementation from the API mode', () {
    final mockContainer = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(ApiMode.mock)],
    );
    addTearDown(mockContainer.dispose);
    expect(
      mockContainer.read(ordersRepositoryProvider),
      isA<MockOrdersRepository>(),
    );

    final realContainer = ProviderContainer(
      overrides: [
        apiModeProvider.overrideWithValue(ApiMode.real),
        dioProvider.overrideWithValue(Dio()),
      ],
    );
    addTearDown(realContainer.dispose);
    expect(
      realContainer.read(ordersRepositoryProvider),
      isA<DioOrdersRepository>(),
    );
  });
}
