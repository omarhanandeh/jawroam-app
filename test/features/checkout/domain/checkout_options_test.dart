import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/models/order_status.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  Future<CheckoutOptions> parse(String name, {String? variant}) =>
      fixtures.data(name, CheckoutOptions.fromJson, variant: variant);

  Map<String, dynamic> method([Map<String, dynamic> extra = const {}]) => {
    'method': 'cliq',
    'available': true,
    'unavailable_reason': null,
    'original': {'amount': 10.0, 'currency': 'JOD'},
    'package_discount': {'amount': 0.0, 'currency': 'JOD'},
    'coupon_discount': {'amount': 0.0, 'currency': 'JOD'},
    'payment_discount': {'amount': 0.5, 'currency': 'JOD'},
    'payment_discount_percent': 5,
    'total': {'amount': 9.5, 'currency': 'JOD'},
    'coupon': null,
    ...extra,
  };

  group('fixtures', () {
    test('checkout_options.json: CliQ available, no coupon', () async {
      final options = await parse('checkout_options.json');
      expect(options.package.packageId, 302);
      expect(options.contactPhone, '+962791234567');
      expect(options.couponCode, isNull);
      expect(options.hasAvailableMethod, isTrue);
      final cliq = options.cliq!;
      expect(cliq.available, isTrue);
      expect(cliq.unavailableReason, isNull);
      expect(cliq.original, const Money(9.0, 'JOD'));
      expect(cliq.paymentDiscount, const Money(0.45, 'JOD'));
      expect(cliq.paymentDiscountPercent, 5);
      expect(cliq.total, const Money(8.55, 'JOD'));
      expect(cliq.coupon, isNull);
      expect(cliq.couponApplied, isFalse);
      final destination = options.destination!;
      expect(destination.slug, 'turkey');
      expect(destination.type, DestinationType.country);
      expect(destination.name, 'تركيا');
      expect(destination.nameAlt, 'Turkey');
      expect(destination.flagUrl, endsWith('/flags/tr.svg'));
    });

    test('every unavailable reason parses', () async {
      for (final reason in UnavailableReason.values) {
        if (reason == UnavailableReason.unknown) continue;
        final options = await parse(
          'checkout_options_unavailable.json',
          variant: reason.wire,
        );
        expect(options.cliq!.available, isFalse, reason: reason.wire);
        expect(options.cliq!.unavailableReason, reason);
        expect(options.hasAvailableMethod, isFalse);
      }
    });

    test('applied coupon', () async {
      final options = await parse(
        'checkout_options_coupon.json',
        variant: 'applied',
      );
      expect(options.couponCode, 'SAVE10');
      final coupon = options.cliq!.coupon!;
      expect(coupon.applied, isTrue);
      expect(coupon.reason, isNull);
      expect(coupon.percentage, 10);
      expect(options.cliq!.couponApplied, isTrue);
      expect(options.cliq!.couponDiscount.isPositive, isTrue);
    });

    test('every coupon reason parses', () async {
      for (final reason in CouponReason.values) {
        if (reason == CouponReason.unknown) continue;
        final options = await parse(
          'checkout_options_coupon.json',
          variant: reason.wire,
        );
        final coupon = options.cliq!.coupon!;
        expect(coupon.applied, isFalse, reason: reason.wire);
        expect(coupon.reason, reason);
        expect(options.couponCode, isNotNull);
      }
      final floor = await parse(
        'checkout_options_coupon.json',
        variant: 'coupon_below_minimum_price',
      );
      expect(floor.cliq!.coupon!.reducedByFloor, isTrue);
    });
  });

  group('tolerant parsing', () {
    test('unknown coupon reason falls back to unknown', () {
      final option = PaymentMethodOption.fromJson(
        method({
          'coupon': {'applied': false, 'reason': 'coupon_new_rule'},
        }),
      );
      expect(option.coupon!.reason, CouponReason.unknown);
      expect(option.coupon!.reducedByFloor, isFalse);
    });

    test('a not-applied coupon without reason is unknown', () {
      final option = PaymentMethodOption.fromJson(
        method({
          'coupon': {'applied': false},
        }),
      );
      expect(option.coupon!.reason, CouponReason.unknown);
    });

    test('unknown or missing unavailable reason is unknown', () {
      for (final reason in [null, 'cliq_new_reason']) {
        final option = PaymentMethodOption.fromJson(
          method({'available': false, 'unavailable_reason': reason}),
        );
        expect(option.unavailableReason, UnavailableReason.unknown);
      }
    });

    test('open_order is read only with cliq_daily_limit', () {
      PaymentMethodOption option(String reason, Object? open) =>
          PaymentMethodOption.fromJson(
            method({
              'available': false,
              'unavailable_reason': reason,
              'open_order': open,
            }),
          );
      const open = {'order_id': 1201, 'status': 'awaiting_payment'};
      expect(
        option('cliq_daily_limit', open).openOrder,
        const OpenOrderRef(orderId: 1201, status: OrderStatus.awaitingPayment),
      );
      expect(
        option('cliq_daily_limit', {
          'order_id': '1202',
          'status': 'processing',
        }).openOrder,
        const OpenOrderRef(orderId: 1202, status: OrderStatus.processing),
      );
      // Nothing to open: both keys null, no object, or a server that
      // doesn't send it yet.
      expect(
        option('cliq_daily_limit', {
          'order_id': null,
          'status': null,
        }).openOrder,
        isNull,
      );
      expect(option('cliq_daily_limit', null).openOrder, isNull);
      expect(option('cliq_daily_limit', 'x').openOrder, isNull);
      // Another reason never carries it.
      expect(option('cliq_disabled', open).openOrder, isNull);
      // A status this app doesn't know still opens the order.
      final unknown = option('cliq_daily_limit', {
        'order_id': 7,
        'status': 'on_hold',
      }).openOrder!;
      expect(unknown.orderId, 7);
      expect(unknown.status, isNull);
    });

    test('the cliq_daily_limit fixture carries its open order', () async {
      final options = await parse(
        'checkout_options_unavailable.json',
        variant: 'cliq_daily_limit',
      );
      expect(
        options.cliq!.openOrder,
        const OpenOrderRef(orderId: 1201, status: OrderStatus.awaitingPayment),
      );
    });

    test('a non-boolean available counts as unavailable', () {
      final option = PaymentMethodOption.fromJson(method({'available': 'yes'}));
      expect(option.available, isFalse);
    });

    test('missing discounts are 0 and a missing original is the total', () {
      final option = PaymentMethodOption.fromJson({
        'method': 'cliq',
        'available': true,
        'total': {'amount': 9.5, 'currency': 'JOD'},
      });
      expect(option.original, const Money(9.5, 'JOD'));
      expect(option.packageDiscount.isZero, isTrue);
      expect(option.couponDiscount.isZero, isTrue);
      expect(option.paymentDiscount.isZero, isTrue);
      expect(option.paymentDiscountPercent, 0);
    });

    test('unknown methods are skipped; card is kept', () async {
      final body = await fixtures.load('checkout_options.json');
      final data = body['data'] as Map<String, dynamic>;
      data['methods'] = [
        method({'method': 'apple_pay'}),
        method({'method': 'card', 'available': false}),
        method(),
      ];
      final options = CheckoutOptions.fromJson(data);
      expect(options.methods.map((m) => m.method), [
        PaymentMethod.card,
        PaymentMethod.cliq,
      ]);
      expect(options.option(PaymentMethod.card)!.available, isFalse);
    });

    test('a missing or nameless destination is null', () async {
      final json = Map<String, dynamic>.from(
        (await fixtures.load('checkout_options.json'))['data'] as Map,
      );
      json.remove('destination');
      expect(CheckoutOptions.fromJson(json).destination, isNull);
      json['destination'] = {'slug': 'turkey', 'name': ''};
      expect(CheckoutOptions.fromJson(json).destination, isNull);
      json['destination'] = {'name': 'أوروبا', 'type': 'region'};
      final region = CheckoutOptions.fromJson(json).destination!;
      expect(region.type, DestinationType.region);
      expect(region.slug, isNull);
      expect(region.flagUrl, isNull);
    });

    test('a missing package throws', () {
      expect(
        () => CheckoutOptions.fromJson({'methods': []}),
        throwsFormatException,
      );
    });
  });

  group('CouponReason', () {
    test('informational reasons', () {
      expect(
        CouponReason.values.where((r) => r.isInformational),
        unorderedEquals([
          CouponReason.packageOfferBetter,
          CouponReason.noSaving,
          CouponReason.belowMinimumPrice,
        ]),
      );
    });

    test('tryParse tells coupon error codes apart', () {
      expect(CouponReason.tryParse('coupon_used_up'), CouponReason.usedUp);
      expect(CouponReason.tryParse('cliq_daily_limit'), isNull);
      expect(CouponReason.tryParse('unknown'), isNull);
    });

    test(
      'every coupon error code of POST /orders has an error fixture',
      () async {
        for (final reason in CouponReason.values.where(
          (r) => r != CouponReason.unknown && !r.isInformational,
        )) {
          final e = await fixtures.apiException(reason.wire);
          expect(e.statusCode, 422, reason: reason.wire);
          expect(CouponReason.tryParse(e.errorCode), reason);
        }
      },
    );
  });
}
