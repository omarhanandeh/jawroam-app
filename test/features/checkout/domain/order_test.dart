import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  Future<Order> order(String name) => fixtures.data(name, Order.fromOrderData);

  Future<Map<String, dynamic>> raw(String name) async {
    final body = await fixtures.load(name);
    return (body['data'] as Map<String, dynamic>)['order']
        as Map<String, dynamic>;
  }

  const ar = Locale('ar');
  const en = Locale('en');

  group('every esim fixture parses', () {
    const expected = {
      'esim_awaiting_payment.json': OrderStatus.awaitingPayment,
      'esim_processing.json': OrderStatus.processing,
      'esim_ready.json': OrderStatus.ready,
      'esim_ready_preparing.json': OrderStatus.ready,
      'esim_active_data.json': OrderStatus.active,
      'esim_active_unlimited.json': OrderStatus.active,
      'esim_active_no_usage.json': OrderStatus.active,
      'esim_expired.json': OrderStatus.expired,
      'esim_cancelled.json': OrderStatus.cancelled,
      'esim_failed.json': OrderStatus.failed,
      'orders_create.json': OrderStatus.awaitingPayment,
      'orders_create_coupon.json': OrderStatus.awaitingPayment,
      'esim_agent.json': OrderStatus.active,
    };
    for (final MapEntry(key: name, value: status) in expected.entries) {
      test(name, () async {
        final o = await order(name);
        expect(o.status, status);
        expect(
          o.paymentMethod,
          name == 'esim_agent.json'
              ? OrderPaymentMethod.agent
              : OrderPaymentMethod.cliq,
        );
        expect(o.orderNumber, startsWith('JW-'));
        expect(o.package.destination, isNotNull);
      });
    }
  });

  test('awaiting payment: CliQ block, no eSIM', () async {
    final o = await order('esim_awaiting_payment.json');
    expect(o.cliq, isNotNull);
    expect(o.cliq!.alias, isNotEmpty);
    expect(o.cliq!.amount, o.price);
    expect(o.cliq!.status, CliqStatus.pending);
    expect(o.esim, isNull);
    expect(o.installAvailable, isFalse);
    expect(o.paidAt, isNull);
    expect(o.cancelReason, isNull);
  });

  test('active with coupon: discount block adds up to the price', () async {
    final o = await order('esim_active_data.json');
    final d = o.discount!;
    expect(d.couponCode, 'JAW20');
    expect(d.original, const Money(15.0, 'JOD'));
    expect(d.packageDiscount.isZero, isTrue);
    expect(d.couponDiscount, const Money(3.0, 'JOD'));
    expect(d.paymentDiscount, const Money(0.6, 'JOD'));
    final net =
        d.original.amount -
        d.packageDiscount.amount -
        d.couponDiscount.amount -
        d.paymentDiscount.amount;
    expect(net, closeTo(o.price!.amount, 0.001));
    expect(o.originalPrice, d.original);

    final esim = o.esim!;
    expect(esim.iccid, isNotNull);
    expect(esim.activatedAt, DateTime.utc(2026, 12, 12, 7, 15));
    expect(esim.expiresAt, isNotNull);
    expect(esim.install.available, isTrue);
    expect(esim.install.lpa, startsWith('LPA:1'));
    expect(esim.install.shareUrl, isNotNull);
    final usage = esim.usage!;
    expect(usage.unlimited, isFalse);
    expect(usage.usedBytes, 1288490188);
    expect(usage.totalBytes, 5368709120);
    expect(usage.remainingBytes, 4080218932);
    expect(usage.usedFraction, closeTo(0.24, 0.01));
    expect(usage.updatedAt, isNotNull);
  });

  test('ready without discount', () async {
    final o = await order('esim_ready.json');
    expect(o.discount, isNull);
    expect(o.originalPrice, o.price);
    expect(o.esim!.expiresAt, isNull);
    expect(o.installAvailable, isTrue);
  });

  test('agent order: no CliQ details', () async {
    final o = await order('esim_agent.json');
    expect(o.paymentMethod, OrderPaymentMethod.agent);
    expect(o.cliq, isNull);
    expect(o.price, const Money(9.0, 'JOD'));
    expect(o.installAvailable, isTrue);
  });

  test('ready while preparing: install not available', () async {
    final o = await order('esim_ready_preparing.json');
    expect(o.esim, isNotNull);
    expect(o.esim!.install.available, isFalse);
    expect(o.esim!.install.lpa, isNull);
    expect(o.installAvailable, isFalse);
    expect(o.esim!.usage, isNull);
  });

  test('active unlimited: usage without a total', () async {
    final o = await order('esim_active_unlimited.json');
    expect(o.package.isUnlimited, isTrue);
    expect(o.package.dailyCap!.perDay, isTrue);
    final usage = o.esim!.usage!;
    expect(usage.unlimited, isTrue);
    expect(usage.totalBytes, isNull);
    expect(usage.remainingBytes, isNull);
    expect(usage.usedFraction, isNull);
    // The server sends `daily: null` for now (API.md §2.4).
    expect(usage.daily, isNull);
  });

  test('usage.daily parses when set, and only for unlimited', () {
    const daily = {
      'used_bytes': 734003200,
      'cap_bytes': 1073741824,
      'remaining_bytes': 339738624,
      'capped': false,
      'after_cap': '512 Kbps',
    };
    final usage = EsimUsage.fromJsonOrNull({
      'used_bytes': 3221225472,
      'total_bytes': null,
      'remaining_bytes': null,
      'unlimited': true,
      'updated_at': null,
      'daily': daily,
    })!;
    final d = usage.daily!;
    expect(d.usedBytes, 734003200);
    expect(d.capBytes, 1073741824);
    expect(d.remainingBytes, 339738624);
    expect(d.capped, isFalse);
    expect(d.afterCap, '512 Kbps');

    expect(
      EsimDailyUsage.fromJsonOrNull({...daily, 'capped': true})!.capped,
      isTrue,
    );
    expect(EsimDailyUsage.fromJsonOrNull({'used_bytes': 1}), isNull);
    expect(EsimDailyUsage.fromJsonOrNull('x'), isNull);
    // A data eSIM never has a daily counter.
    expect(
      EsimUsage.fromJsonOrNull({
        'used_bytes': 1,
        'total_bytes': 2,
        'unlimited': false,
        'daily': daily,
      })!.daily,
      isNull,
    );
  });

  test('active with no usage reading yet', () async {
    final o = await order('esim_active_no_usage.json');
    expect(o.esim!.usage, isNull);
  });

  test('cancelled by admin is rejected', () async {
    final o = await order('esim_cancelled.json');
    expect(o.cancelReason, CancelReason.rejected);
    expect(o.esim, isNull);
  });

  test('orders list pages parse', () async {
    final page1 = await fixtures.data('esims_list.json', OrderPage.fromJson);
    expect(page1.items, isNotEmpty);
    expect(page1.pagination.hasMore, isTrue);
    expect(page1.items.any((o) => o.discount != null), isTrue);
    expect(page1.items.any((o) => o.discount == null), isTrue);

    final page2 = await fixtures.data(
      'esims_list_page2.json',
      OrderPage.fromJson,
    );
    expect(page2.items, isNotEmpty);
    expect(page2.pagination.page, 2);

    final empty = await fixtures.data('esims_empty.json', OrderPage.fromJson);
    expect(empty.items, isEmpty);
    expect(empty.pagination.hasMore, isFalse);
  });

  group('title', () {
    test('built from the destination', () async {
      final o = await order('esim_active_data.json');
      expect(o.title(ar), contains('تركيا'));
      expect(o.title(ar), contains('5 GB'));
      expect(o.title(en), contains('5 GB'));
      expect(o.title(en), contains('30 days'));
    });

    test('falls back to the name without a destination', () async {
      final json = await raw('esim_active_data.json');
      (json['package'] as Map<String, dynamic>)['destination'] = null;
      final o = Order.fromJson(json);
      expect(o.package.destination, isNull);
      expect(o.title(en), 'Turkey 5GB 30 Days');
    });

    test('unlimited', () async {
      final o = await order('esim_active_unlimited.json');
      expect(o.title(en), contains('Unlimited'));
    });
  });

  group('tolerant parsing', () {
    test('unknown status falls back to processing', () async {
      final json = await raw('esim_ready.json');
      json['status'] = 'on_hold';
      expect(Order.fromJson(json).status, OrderStatus.processing);
    });

    test('unknown cancel reason is cancelled', () async {
      final json = await raw('esim_cancelled.json');
      json['cancel_reason'] = 'fraud';
      expect(Order.fromJson(json).cancelReason, CancelReason.cancelled);
      json['cancel_reason'] = null;
      expect(Order.fromJson(json).cancelReason, CancelReason.cancelled);
    });

    test('cancel reason is ignored for other statuses', () async {
      final json = await raw('esim_ready.json');
      json['cancel_reason'] = 'rejected';
      expect(Order.fromJson(json).cancelReason, isNull);
    });

    test('unknown package type and destination type', () async {
      final json = await raw('esim_ready.json');
      final package = json['package'] as Map<String, dynamic>;
      package['type'] = 'voice';
      (package['destination'] as Map<String, dynamic>)['type'] = 'planet';
      final o = Order.fromJson(json);
      expect(o.package.type, isNull);
      expect(o.package.destination!.type, DestinationType.country);
      expect(o.title(en), isNotEmpty);
    });

    test('payment method: unknown is other, never CliQ', () async {
      final json = await raw('esim_awaiting_payment.json');
      expect(Order.fromJson(json).paymentMethod, OrderPaymentMethod.cliq);
      for (final (value, method) in [
        ('card', OrderPaymentMethod.card),
        ('agent', OrderPaymentMethod.agent),
        ('wallet', OrderPaymentMethod.other),
        ('other', OrderPaymentMethod.other),
        (null, OrderPaymentMethod.other),
      ]) {
        // The cliq block is ignored unless the order is CliQ.
        final o = Order.fromJson({...json, 'payment_method': value});
        expect(o.paymentMethod, method, reason: '$value');
        expect(o.cliq, isNull, reason: '$value');
      }
    });

    test('a missing price is null', () async {
      final json = await raw('esim_ready.json');
      final o = Order.fromJson({...json, 'price': null});
      expect(o.price, isNull);
      expect(o.originalPrice, isNull);

      final discounted = await raw('esim_active_data.json');
      final d = Order.fromJson({...discounted, 'price': null});
      expect(d.price, isNull);
      expect(d.originalPrice, const Money(15.0, 'JOD'));
    });

    test('a legacy CliQ order without an amount has no CliQ details', () async {
      final json = await raw('esim_cancelled.json');
      (json['cliq'] as Map<String, dynamic>)['amount'] = null;
      final o = Order.fromJson({...json, 'price': null});
      expect(o.paymentMethod, OrderPaymentMethod.cliq);
      expect(o.cliq, isNull);
    });

    test('CliQ details do not need payment_ref', () async {
      final json = await raw('esim_awaiting_payment.json');
      (json['cliq'] as Map<String, dynamic>).remove('payment_ref');
      expect(Order.fromJson(json).cliq!.alias, 'JAWROAM');
    });

    test('unknown CliQ status is null', () async {
      final json = await raw('esim_awaiting_payment.json');
      (json['cliq'] as Map<String, dynamic>)['status'] = 'held';
      expect(Order.fromJson(json).cliq!.status, isNull);
    });

    test('nullable blocks may be null', () async {
      final json = await raw('esim_active_data.json');
      json['discount'] = null;
      json['cliq'] = null;
      final esim = json['esim'] as Map<String, dynamic>;
      esim['expires_at'] = null;
      esim['usage'] = null;
      esim['install'] = null;
      final o = Order.fromJson(json);
      expect(o.discount, isNull);
      expect(o.cliq, isNull);
      expect(o.esim!.expiresAt, isNull);
      expect(o.esim!.usage, isNull);
      expect(o.esim!.install.available, isFalse);
    });

    test('missing discount amounts are 0', () async {
      final json = await raw('esim_active_data.json');
      final discount = json['discount'] as Map<String, dynamic>;
      discount.remove('coupon_discount');
      discount['payment_discount'] = null;
      final d = Order.fromJson(json).discount!;
      expect(d.couponDiscount.isZero, isTrue);
      expect(d.paymentDiscount.isZero, isTrue);
    });

    test('a bad list row is skipped', () async {
      final body = await fixtures.load('esims_list.json');
      final data = body['data'] as Map<String, dynamic>;
      final items = data['items'] as List;
      final count = items.length;
      items.add({'id': 'x'});
      expect(OrderPage.fromJson(data).items, hasLength(count));
    });

    test('a missing id, order number or package throws', () async {
      final json = await raw('esim_ready.json');
      for (final key in ['id', 'order_number', 'package']) {
        expect(
          () => Order.fromJson({...json, key: null}),
          throwsFormatException,
          reason: key,
        );
      }
      expect(() => Order.fromOrderData({}), throwsFormatException);
    });

    test('package type data keeps data amounts', () async {
      final o = await order('esim_ready.json');
      expect(o.package.type, PackageType.data);
      expect(o.package.dataGb, isNotNull);
    });
  });
}
