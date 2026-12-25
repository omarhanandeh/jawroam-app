import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

Matcher _apiError(String code, {int? status}) => throwsA(
  isA<ApiException>()
      .having((e) => e.errorCode, 'errorCode', code)
      .having((e) => e.statusCode, 'statusCode', status ?? anything),
);

const _jod = 'JOD';

/// A new purchase's `Idempotency-Key`.
String newKey() => const Uuid().v4();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  group('normalizeCoupon', () {
    test('trims, upper-cases, and drops blanks', () {
      expect(CheckoutRepository.normalizeCoupon(' save10 '), 'SAVE10');
      expect(CheckoutRepository.normalizeCoupon('  '), isNull);
      expect(CheckoutRepository.normalizeCoupon(null), isNull);
    });
  });

  group('MockCheckoutRepository', () {
    late DateTime now;
    late MockOrderBook book;
    late MockCheckoutRepository repo;
    String? phone;

    setUp(() {
      now = DateTime.utc(2026, 12, 16, 9);
      phone = '+962791234567';
      book = MockOrderBook(now: () => now);
      repo = MockCheckoutRepository(fixtures, book, signedInPhone: () => phone);
    });

    group('options', () {
      test('the fixture package without a matching offer', () async {
        final options = await repo.options(302, 15);
        expect(options.package.packageId, 302);
        expect(options.cliq!.total, const Money(8.55, _jod));
        expect(options.contactPhone, '+962791234567');
        expect(options.couponCode, isNull);
        expect(options.cliq!.coupon, isNull);
      });

      test('shows the requested offer with its own prices', () async {
        // 30 days, 5 GB: 15.00 − 1.50 package discount = 13.50; − 5 % 0.68.
        final options = await repo.options(303, 30);
        expect(options.package.packageId, 303);
        final cliq = options.cliq!;
        expect(cliq.original, const Money(15.0, _jod));
        expect(cliq.packageDiscount, const Money(1.5, _jod));
        expect(cliq.couponDiscount.isZero, isTrue);
        expect(cliq.paymentDiscount, const Money(0.68, _jod));
        expect(cliq.total, const Money(12.82, _jod));
        expect(options.destination!.slug, 'turkey');
      });

      test('the destination comes from the offer', () async {
        final options = await repo.options(460, 7);
        final destination = options.destination!;
        expect(destination.slug, 'europe');
        expect(destination.type, DestinationType.region);
        expect(destination.name, 'أوروبا');
        expect(destination.nameAlt, 'Europe');
        expect(destination.flagUrl, isNull);
      });

      test('per-day unlimited picks the offer by days', () async {
        final options = await repo.options(318, 7);
        expect(options.package.days, 7);
        expect(options.package.isUnlimited, isTrue);
        expect(options.cliq!.original, const Money(21.0, _jod));
      });

      test('a fixed-duration unlimited ignores days', () async {
        final options = await repo.options(450, null);
        expect(options.package.days, 10);
      });

      test('per-day unlimited without days is days_required', () async {
        await expectLater(
          repo.options(318, null),
          _apiError('days_required', status: 422),
        );
        await expectLater(repo.options(318, 5), _apiError('days_required'));
      });

      test('package 999 is package_not_found', () async {
        await expectLater(
          repo.options(999, 7),
          _apiError('package_not_found', status: 404),
        );
      });

      test(
        'the trigger packages give each unavailable reason with 200',
        () async {
          for (final MapEntry(key: id, value: reason)
              in MockCheckoutRepository.unavailablePackages.entries) {
            final options = await repo.options(id, 7);
            expect(options.cliq!.available, isFalse);
            expect(options.cliq!.unavailableReason!.wire, reason);
          }
        },
      );

      test('SAVE10 applies, and is normalised', () async {
        final options = await repo.options(302, 15, couponCode: ' save10 ');
        expect(options.couponCode, 'SAVE10');
        final cliq = options.cliq!;
        expect(cliq.couponApplied, isTrue);
        expect(cliq.couponDiscount, const Money(0.9, _jod));
        expect(cliq.paymentDiscount, const Money(0.41, _jod));
        expect(cliq.total, const Money(7.69, _jod));
      });

      test('SAVE10 on a package whose discount saves as much loses', () async {
        // 10 % of 15.00 is 1.50, the same as the package discount: the
        // coupon has to save strictly more.
        final options = await repo.options(303, 30, couponCode: 'SAVE10');
        final cliq = options.cliq!;
        expect(cliq.couponApplied, isFalse);
        expect(cliq.coupon!.reason, CouponReason.packageOfferBetter);
        expect(cliq.packageDiscount, const Money(1.5, _jod));
        expect(cliq.couponDiscount.isZero, isTrue);
      });

      test('every trigger code gives its reason with 200', () async {
        for (final MapEntry(key: code, value: reason)
            in MockCheckoutRepository.couponReasons.entries) {
          final options = await repo.options(302, 15, couponCode: code);
          expect(options.couponCode, code);
          expect(options.cliq!.coupon!.applied, isFalse, reason: code);
          expect(options.cliq!.coupon!.reason!.wire, reason);
          expect(options.cliq!.couponDiscount.isZero, isTrue);
          expect(options.cliq!.total, const Money(8.55, _jod));
        }
        final other = await repo.options(302, 15, couponCode: 'NOPE');
        expect(other.cliq!.coupon!.reason, CouponReason.invalid);
        final lastUse = await repo.options(302, 15, couponCode: 'LASTUSE');
        expect(lastUse.cliq!.couponApplied, isTrue);
      });

      test(
        'after the daily limit of CliQ orders, CliQ is unavailable',
        () async {
          await repo.createOrder(301, 7, idempotencyKey: newKey());
          expect((await repo.options(302, 15)).cliq!.available, isTrue);
          await repo.createOrder(303, 30, idempotencyKey: newKey());
          final options = await repo.options(302, 15);
          expect(
            options.cliq!.unavailableReason,
            UnavailableReason.cliqDailyLimit,
          );
        },
      );

      test('guests and suspended users are refused', () async {
        phone = null;
        await expectLater(
          repo.options(302, 15),
          _apiError(ApiErrorCode.unauthenticated, status: 401),
        );
        phone = '0790000009';
        await expectLater(
          repo.options(302, 15),
          _apiError(ApiErrorCode.accountSuspended, status: 403),
        );
      });
    });

    group('createOrder', () {
      test('creates an awaiting-payment CliQ order for the offer', () async {
        final order = await repo.createOrder(303, 30, idempotencyKey: newKey());
        expect(order.id, MockOrderBook.firstId);
        expect(order.status, OrderStatus.awaitingPayment);
        expect(order.orderNumber, 'JW-20261216-1301');
        expect(order.createdAt, now);
        expect(order.package.packageId, 303);
        expect(order.package.destination!.slug, 'turkey');
        expect(order.price, const Money(12.82, _jod));
        expect(order.cliq!.amount, order.price);
        expect(order.cliq!.paymentRef, hasLength(6));
        expect(order.cliq!.status, CliqStatus.pending);
        expect(order.discount!.couponCode, isNull);
        expect(order.discount!.packageDiscount, const Money(1.5, _jod));
        expect(book.find(order.id), isNotNull);
      });

      test('a region order has the region destination', () async {
        final order = await repo.createOrder(460, 7, idempotencyKey: newKey());
        expect(order.package.destination!.slug, 'europe');
        expect(order.package.days, 7);
      });

      test('an applied coupon is on the order', () async {
        final order = await repo.createOrder(
          302,
          15,
          idempotencyKey: newKey(),
          couponCode: 'save10',
        );
        expect(order.discount!.couponCode, 'SAVE10');
        expect(order.discount!.couponDiscount, const Money(0.9, _jod));
        expect(order.price, const Money(7.69, _jod));
      });

      test('a coupon that loses is dropped', () async {
        for (final code in ['PKGBETTER', 'NOSAVING', 'FLOOR']) {
          final book = MockOrderBook(now: () => now);
          final repo = MockCheckoutRepository(
            fixtures,
            book,
            signedInPhone: () => phone,
          );
          final order = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
            couponCode: code,
          );
          expect(order.discount!.couponCode, isNull, reason: code);
          expect(order.price, const Money(8.55, _jod));
        }
      });

      test('a third CliQ order the same Amman day is refused', () async {
        await repo.createOrder(302, 15, idempotencyKey: newKey());
        await repo.createOrder(303, 30, idempotencyKey: newKey());
        await expectLater(
          repo.createOrder(301, 7, idempotencyKey: newKey()),
          _apiError('cliq_daily_limit', status: 429),
        );
        // 20:59 UTC is still the same day in Amman.
        now = DateTime.utc(2026, 12, 16, 20, 59);
        await expectLater(
          repo.createOrder(301, 7, idempotencyKey: newKey()),
          _apiError('cliq_daily_limit'),
        );
        // 21:00 UTC is midnight in Amman.
        now = DateTime.utc(2026, 12, 16, 21);
        final next = await repo.createOrder(301, 7, idempotencyKey: newKey());
        expect(next.id, MockOrderBook.firstId + 2);
        expect(book.created.first['id'], next.id);
      });

      test('the daily limit names the open order it created', () async {
        await repo.createOrder(303, 30, idempotencyKey: newKey());
        final created = await repo.createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        final data = {'order_id': created.id, 'status': 'awaiting_payment'};
        await expectLater(
          repo.createOrder(301, 7, idempotencyKey: newKey()),
          throwsA(isA<ApiException>().having((e) => e.data, 'data', data)),
        );
        final options = await repo.options(301, 7);
        expect(
          options.cliq!.unavailableReason,
          UnavailableReason.cliqDailyLimit,
        );
        expect(
          options.cliq!.openOrder,
          OpenOrderRef(
            orderId: created.id,
            status: OrderStatus.awaitingPayment,
          ),
        );
      });

      test('an order that moved on is no longer offered', () async {
        var status = 'processing';
        final repo = MockCheckoutRepository(
          fixtures,
          book,
          signedInPhone: () => phone,
          currentOrder: (id) async => {...book.find(id)!, 'status': status},
        );
        await repo.createOrder(303, 30, idempotencyKey: newKey());
        final created = await repo.createOrder(
          302,
          15,
          idempotencyKey: newKey(),
        );
        expect(
          (await repo.options(301, 7)).cliq!.openOrder,
          OpenOrderRef(orderId: created.id, status: OrderStatus.processing),
        );
        status = 'ready';
        expect((await repo.options(301, 7)).cliq!.openOrder, isNull);
        await expectLater(
          repo.createOrder(301, 7, idempotencyKey: newKey()),
          throwsA(
            isA<ApiException>().having((e) => e.data, 'data', {
              'order_id': null,
              'status': null,
            }),
          ),
        );
      });

      group('a repeated purchase returns the first order', () {
        test(
          'with the same key, whatever happened to it, for 24 hours',
          () async {
            var status = 'awaiting_payment';
            final repo = MockCheckoutRepository(
              fixtures,
              book,
              signedInPhone: () => phone,
              currentOrder: (id) async => {...book.find(id)!, 'status': status},
            );
            final key = newKey();
            final first = await repo.createOrder(302, 15, idempotencyKey: key);
            status = 'cancelled';
            now = now.add(const Duration(hours: 23));
            final again = await repo.createOrder(302, 15, idempotencyKey: key);
            expect(again.id, first.id);
            expect(again.status, OrderStatus.cancelled);
            expect(book.created, hasLength(1));
            now = now.add(const Duration(hours: 1));
            final later = await repo.createOrder(302, 15, idempotencyKey: key);
            expect(later.id, isNot(first.id));
          },
        );

        test('with another key, while it’s open, for 10 minutes', () async {
          final first = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
          );
          // The coupon isn't applied to the order that exists.
          final again = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
            couponCode: 'SAVE10',
          );
          expect(again.id, first.id);
          expect(again.price, first.price);
          now = now.add(MockOrderBook.repeatWindow);
          final later = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
          );
          expect(later.id, isNot(first.id));
        });

        test('even once the daily limit is reached', () async {
          final first = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
          );
          await repo.createOrder(303, 30, idempotencyKey: newKey());
          expect(book.reachedDailyLimit, isTrue);
          final again = await repo.createOrder(
            302,
            15,
            idempotencyKey: newKey(),
          );
          expect(again.id, first.id);
        });

        test('but other days of a per-day package are another offer', () async {
          final first = await repo.createOrder(
            318,
            7,
            idempotencyKey: newKey(),
          );
          final other = await repo.createOrder(
            318,
            3,
            idempotencyKey: newKey(),
          );
          expect(other.id, isNot(first.id));
        });

        test('and a refused request doesn’t use up its key', () async {
          final key = newKey();
          await expectLater(
            repo.createOrder(
              302,
              15,
              idempotencyKey: key,
              couponCode: 'LASTUSE',
            ),
            _apiError('coupon_used_up'),
          );
          final order = await repo.createOrder(302, 15, idempotencyKey: key);
          expect(book.created.single['id'], order.id);
        });
      });

      test('trigger package 906 names the fixture order', () async {
        await expectLater(
          repo.createOrder(906, 7, idempotencyKey: newKey()),
          throwsA(
            isA<ApiException>().having((e) => e.data, 'data', {
              'order_id': 1201,
              'status': 'awaiting_payment',
            }),
          ),
        );
        expect((await repo.options(906, 7)).cliq!.openOrder!.orderId, 1201);
      });

      test('trigger packages throw their error fixture', () async {
        const expected = {
          901: ('cliq_unavailable', 409),
          902: ('cliq_jordan_only', 409),
          904: ('package_not_supported', 409),
          905: ('cliq_disabled', 409),
          906: ('cliq_daily_limit', 429),
          907: ('currency_unavailable', 503),
          999: ('package_not_found', 404),
        };
        for (final MapEntry(key: id, value: (code, status))
            in expected.entries) {
          await expectLater(
            repo.createOrder(id, 7, idempotencyKey: newKey()),
            _apiError(code, status: status),
          );
        }
        await expectLater(
          repo.createOrder(318, null, idempotencyKey: newKey()),
          _apiError('days_required', status: 422),
        );
        expect(book.created, isEmpty);
      });

      test('refused coupons throw the 422 coupon error', () async {
        const expected = {
          'LASTUSE': 'coupon_used_up',
          'BADCODE': 'coupon_invalid',
          'EXPIRED': 'coupon_expired',
          'USEDUP': 'coupon_used_up',
          'ONCEONLY': 'coupon_customer_limit',
          'EUROPEONLY': 'coupon_not_for_package',
          'CARDONLY': 'coupon_not_for_payment_method',
          'WHATEVER': 'coupon_invalid',
        };
        for (final MapEntry(key: code, value: error) in expected.entries) {
          await expectLater(
            repo.createOrder(
              302,
              15,
              idempotencyKey: newKey(),
              couponCode: code,
            ),
            _apiError(error, status: 422),
          );
        }
        expect(book.created, isEmpty);
      });
    });
  });

  group('DioCheckoutRepository', () {
    late FakeAdapter adapter;
    late DioCheckoutRepository repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = DioCheckoutRepository(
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

    test(
      'GET /checkout/options sends days, and coupon_code only when given',
      () async {
        adapter.reply(200, await fixtures.load('checkout_options.json'));
        final options = await repo.options(302, 15);
        expect(last().method, 'GET');
        expect(last().uri.path, '/api/v1/mobile/checkout/options');
        expect(last().queryParameters, {'package_id': 302, 'days': 15});
        expect(options.cliq!.total, const Money(8.55, _jod));

        adapter.reply(
          200,
          await fixtures.load(
            'checkout_options_coupon.json',
            variant: 'applied',
          ),
        );
        final withCoupon = await repo.options(302, 15, couponCode: ' save10 ');
        expect(last().queryParameters, {
          'package_id': 302,
          'days': 15,
          'coupon_code': 'SAVE10',
        });
        expect(withCoupon.cliq!.couponApplied, isTrue);

        adapter.reply(200, await fixtures.load('checkout_options.json'));
        await repo.options(302, 15, couponCode: '  ');
        expect(last().queryParameters, {'package_id': 302, 'days': 15});
      },
    );

    test('parses every unavailable and coupon variant', () async {
      for (final reason in MockCheckoutRepository.unavailablePackages.values) {
        adapter.reply(
          200,
          await fixtures.load(
            'checkout_options_unavailable.json',
            variant: reason,
          ),
        );
        final options = await repo.options(901, 7);
        expect(options.cliq!.unavailableReason!.wire, reason);
      }
      for (final reason in MockCheckoutRepository.couponReasons.values) {
        adapter.reply(
          200,
          await fixtures.load('checkout_options_coupon.json', variant: reason),
        );
        final options = await repo.options(302, 15, couponCode: 'X');
        expect(options.cliq!.coupon!.reason!.wire, reason);
      }
    });

    test(
      'POST /orders sends days, cliq, and coupon_code only when given',
      () async {
        adapter.reply(201, await fixtures.load('orders_create.json'));
        final order = await repo.createOrder(302, 15, idempotencyKey: newKey());
        expect(last().method, 'POST');
        expect(last().uri.path, '/api/v1/mobile/orders');
        expect(last().data, {
          'package_id': 302,
          'days': 15,
          'payment_method': 'cliq',
        });
        expect(order.id, 1201);
        expect(order.cliq!.paymentRef, '482913');

        adapter.reply(201, await fixtures.load('orders_create_coupon.json'));
        final withCoupon = await repo.createOrder(
          302,
          15,
          idempotencyKey: newKey(),
          couponCode: 'save10',
        );
        expect(last().data, {
          'package_id': 302,
          'days': 15,
          'payment_method': 'cliq',
          'coupon_code': 'SAVE10',
        });
        expect(withCoupon.discount!.couponCode, 'SAVE10');
      },
    );

    test('POST /orders sends the Idempotency-Key header', () async {
      adapter.reply(201, await fixtures.load('orders_create.json'));
      final key = newKey();
      await repo.createOrder(302, 15, idempotencyKey: key);
      expect(last().headers['Idempotency-Key'], key);
      // The client's own headers are still there.
      expect(last().headers['Accept-Language'], 'ar');
    });

    test('POST /orders reads a 200 like a 201', () async {
      adapter
        ..reply(201, await fixtures.load('orders_create.json'))
        ..reply(200, await fixtures.load('orders_create.json'));
      final key = newKey();
      final created = await repo.createOrder(302, 15, idempotencyKey: key);
      final repeated = await repo.createOrder(302, 15, idempotencyKey: key);
      expect(repeated.id, created.id);
      expect(repeated.cliq!.paymentRef, created.cliq!.paymentRef);
    });

    test('maps every POST /orders error fixture', () async {
      const codes = [
        'cliq_unavailable',
        'cliq_jordan_only',
        'package_not_supported',
        'cliq_disabled',
        'cliq_daily_limit',
        'coupon_invalid',
        'coupon_expired',
        'coupon_used_up',
        'coupon_customer_limit',
        'coupon_not_for_package',
        'coupon_not_for_payment_method',
        'currency_unavailable',
        'package_not_found',
        'days_required',
        'validation_failed',
      ];
      for (final code in codes) {
        final fixture = await fixtures.load('errors/$code.json');
        final status = fixture['http_status'] as int;
        adapter.reply(status, fixture['body'] as Object);
        await expectLater(
          repo.createOrder(302, 15, idempotencyKey: newKey()),
          _apiError(code, status: status),
        );
      }

      adapter.reply(503, errorBody('maintenance'));
      await expectLater(repo.options(302, 15), _apiError('maintenance'));

      adapter.fail(DioExceptionType.receiveTimeout);
      await expectLater(
        repo.createOrder(302, 15, idempotencyKey: newKey()),
        _apiError(ApiErrorCode.networkError),
      );
    });
  });

  test('the provider picks the implementation from the API mode', () {
    final mockContainer = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(ApiMode.mock)],
    );
    addTearDown(mockContainer.dispose);
    expect(
      mockContainer.read(checkoutRepositoryProvider),
      isA<MockCheckoutRepository>(),
    );

    final realContainer = ProviderContainer(
      overrides: [
        apiModeProvider.overrideWithValue(ApiMode.real),
        dioProvider.overrideWithValue(Dio()),
      ],
    );
    addTearDown(realContainer.dispose);
    expect(
      realContainer.read(checkoutRepositoryProvider),
      isA<DioCheckoutRepository>(),
    );
  });
}
