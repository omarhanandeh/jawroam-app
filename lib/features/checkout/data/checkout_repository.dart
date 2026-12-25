// Checkout: `GET /checkout/options` and `POST /orders` (API.md §6.1, §6.2).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_delay.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart' show MockAuthRepository;
import '../../esims/data/orders_repository.dart';
import '../domain/checkout_options.dart';
import '../domain/order.dart';
import 'mock_order_book.dart';

/// Checkout calls. Both methods always send [days] when it's given: the app
/// passes the offer's `days`, which the server ignores when it isn't needed
/// (API.md §6.1). Both throw `ApiException` when the request fails.
abstract class CheckoutRepository {
  /// The price breakdown per method for [packageId] and [days], with
  /// [couponCode] when the user applied one. An unusable code doesn't fail:
  /// the method's `coupon` carries the reason.
  Future<CheckoutOptions> options(
    int packageId,
    int? days, {
    String? couponCode,
  });

  /// Creates a CliQ order (`payment_method: cliq`). Send [couponCode] only
  /// when the last [options] had it applied.
  ///
  /// [idempotencyKey] names the purchase: send the same one on every retry
  /// of it, and a new one for a new purchase. A repeated purchase returns
  /// the order it already created (200 instead of 201), whose status can be
  /// later than `awaiting_payment` (API.md §6.2).
  Future<Order> createOrder(
    int packageId,
    int? days, {
    required String idempotencyKey,
    String? couponCode,
  });

  /// The code as the server reads it (`Coupon::normalizeCode()`): trimmed
  /// and upper-cased, or `null` when blank.
  static String? normalizeCoupon(String? code) {
    final normalized = code?.trim().toUpperCase() ?? '';
    return normalized.isEmpty ? null : normalized;
  }
}

/// Answers from the fixtures, with the trigger inputs of
/// `assets/mock_api/README.md` ("Checkout").
///
/// The page shows the requested offer: the package is looked up in
/// `destination_country.json` and `destination_region.json`, and the price
/// lines are worked out from its price like `DiscountService` does (the
/// coupon replaces the package discount only when it saves strictly more;
/// the CliQ discount comes last). An id that's in neither file keeps the
/// fixture's package and prices.
///
/// Created orders go into the [MockOrderBook], which also counts the CliQ
/// orders per day (Amman time) and knows which purchases were repeated.
class MockCheckoutRepository implements CheckoutRepository {
  MockCheckoutRepository(
    this._fixtures,
    this._book, {
    String? Function()? signedInPhone,
    this.currentOrder,
  }) : _signedInPhone = signedInPhone ?? (() => null);

  final MockFixtures _fixtures;
  final MockOrderBook _book;
  final String? Function() _signedInPhone;

  /// The JSON of a created order as it is now (the orders mock moves them
  /// on); as it was created without it.
  final Future<Map<String, dynamic>?> Function(int orderId)? currentOrder;

  Future<Map<String, dynamic>> _current(int id) async =>
      await currentOrder?.call(id) ?? _book.find(id)!;

  static bool _isOpen(Map<String, dynamic> order) =>
      order['status'] == OrderStatus.awaitingPayment.wire ||
      order['status'] == OrderStatus.processing.wire;

  /// The order an earlier request of the same purchase created, or `null`
  /// (`OrderReplay`, API.md §6.2): the one [key] stands for, whatever its
  /// status, or an open one for the same offer from the last 10 minutes.
  Future<Order?> _replay(String key, int packageId, int? offerDays) async {
    final keyed = _book.orderForKey(key);
    if (keyed != null) return Order.fromJson(await _current(keyed));
    for (final id in _book.recentOrdersFor(packageId, offerDays)) {
      final order = await _current(id);
      if (!_isOpen(order)) continue;
      _book.useKey(key, id);
      return Order.fromJson(order);
    }
    return null;
  }

  /// `{order_id, status}` of today's newest CliQ order that's still open
  /// (API.md §6.2), both `null` when the ones the mock created have all
  /// moved on; `null` when it created none (the fixture's order 1201 stays).
  Future<Map<String, dynamic>?> _openOrder() async {
    if (!_book.hasCliqOrderToday) return null;
    for (final id in _book.cliqOrdersToday) {
      final order = await _current(id);
      if (_isOpen(order)) return {'order_id': id, 'status': order['status']};
    }
    return {'order_id': null, 'status': null};
  }

  /// `package_id` → the `unavailable_reason` it triggers.
  static const Map<int, String> unavailablePackages = {
    901: 'cliq_unavailable',
    902: 'cliq_jordan_only',
    904: 'package_not_supported',
    905: 'cliq_disabled',
    906: 'cliq_daily_limit',
  };
  static const int currencyUnavailablePackage = 907;
  static const int unknownPackage = 999;

  /// Codes that apply on `options` (10 %).
  static const String applyingCoupon = 'SAVE10';

  /// Applies on `options`, refused by `POST /orders` as if its last use was
  /// just taken.
  static const String lastUseCoupon = 'LASTUSE';

  /// Code → the coupon reason it gives. Any other code is `coupon_invalid`.
  static const Map<String, String> couponReasons = {
    'BADCODE': 'coupon_invalid',
    'EXPIRED': 'coupon_expired',
    'USEDUP': 'coupon_used_up',
    'ONCEONLY': 'coupon_customer_limit',
    'EUROPEONLY': 'coupon_not_for_package',
    'CARDONLY': 'coupon_not_for_payment_method',
    'PKGBETTER': 'coupon_package_offer_better',
    'NOSAVING': 'coupon_no_saving',
    'FLOOR': 'coupon_below_minimum_price',
  };

  static const List<String> _pages = [
    'destination_country.json',
    'destination_region.json',
  ];

  @override
  Future<CheckoutOptions> options(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    await _signedIn();
    final offer = await _offer(packageId, days);
    final unavailable =
        unavailablePackages[packageId] ??
        (_book.reachedDailyLimit ? 'cliq_daily_limit' : null);
    final body = unavailable == null
        ? await _fixtures.load('checkout_options.json')
        : await _fixtures.load(
            'checkout_options_unavailable.json',
            variant: unavailable,
          );
    final data = body['data'] as Map<String, dynamic>;
    final method = (data['methods'] as List).first as Map<String, dynamic>;
    if (unavailable == 'cliq_daily_limit') {
      method['open_order'] = await _openOrder() ?? method['open_order'];
    }

    final code = CheckoutRepository.normalizeCoupon(couponCode);
    final coupon = code == null ? null : await _couponState(code);
    if (offer != null) {
      data['package'] = offer.package;
      data['destination'] = offer.checkoutDestination;
      final quote = _Quote.of(
        offer.package,
        coupon: coupon,
        paymentPercent: method['payment_discount_percent'] as num,
      );
      method.addAll(quote.methodFields);
      method['coupon'] = quote.coupon;
    } else {
      method['coupon'] = coupon;
    }
    data['coupon'] = code == null ? null : {'code': code};
    final phone = _signedInPhone();
    if (phone != null) {
      data['contact'] = {'phone': _e164(phone)};
    }
    await MockDelay.wait();
    return ApiResponse.parse(body, CheckoutOptions.fromJson).data;
  }

  @override
  Future<Order> createOrder(
    int packageId,
    int? days, {
    required String idempotencyKey,
    String? couponCode,
  }) async {
    await _signedIn();
    // Repeats are answered before every other check.
    final offer = await _offer(packageId, days);
    final offerDays = offer?.perDay ?? false ? days : null;
    final repeated = await _replay(idempotencyKey, packageId, offerDays);
    if (repeated != null) {
      await MockDelay.wait();
      return repeated;
    }

    final reason = unavailablePackages[packageId];
    if (reason != null && reason != 'cliq_daily_limit') {
      return _fixtures.fail(reason);
    }
    if (packageId == currencyUnavailablePackage) {
      return _fixtures.fail('currency_unavailable');
    }
    if (reason != null || _book.reachedDailyLimit) {
      await MockDelay.wait();
      final limit = await _fixtures.apiException('cliq_daily_limit');
      throw ApiException(
        errorCode: limit.errorCode,
        statusCode: limit.statusCode,
        message: limit.message,
        data: await _openOrder() ?? limit.data,
      );
    }

    final code = CheckoutRepository.normalizeCoupon(couponCode);
    Map<String, dynamic>? coupon;
    if (code != null) {
      if (code == lastUseCoupon) return _fixtures.fail('coupon_used_up');
      coupon = await _couponState(code);
      final reason = CouponReason.tryParse(coupon['reason']);
      // `CouponService::forCheckout()` refuses the code; a valid code that
      // doesn't win is dropped and the order is created without it.
      if (reason != null && !reason.isInformational) {
        return _fixtures.fail(reason.wire);
      }
    }

    final body = await _fixtures.load(
      coupon?['applied'] == true
          ? 'orders_create_coupon.json'
          : 'orders_create.json',
    );
    final order =
        (body['data'] as Map<String, dynamic>)['order'] as Map<String, dynamic>;
    final id = _book.nextId;
    final now = _book.now().toUtc();
    order['id'] = id;
    order['order_number'] = 'JW-${_ymd(now)}-${id.toString().padLeft(4, '0')}';
    order['created_at'] = '${now.toIso8601String().split('.').first}+00:00';
    final cliq = order['cliq'] as Map<String, dynamic>;
    cliq['payment_ref'] = (482900 + id).toString();

    if (offer != null) {
      final quote = _Quote.of(offer.package, coupon: coupon, paymentPercent: 5);
      final applied = quote.coupon?['applied'] == true;
      order['package'] = {
        for (final key in const [
          'package_id',
          'type',
          'name',
          'data_gb',
          'data_mb',
          'days',
          'daily_cap',
        ])
          key: offer.package[key],
        'destination': offer.destination,
      };
      order['price'] = quote.total;
      cliq['amount'] = quote.total;
      order['discount'] = quote.hasDiscount
          ? {
              'coupon_code': applied ? code : null,
              'original': quote.original,
              'package_discount': quote.packageDiscount,
              'coupon_discount': quote.couponDiscount,
              'payment_discount': quote.paymentDiscount,
            }
          : null;
    }

    await MockDelay.wait();
    final parsed = ApiResponse.parse(body, Order.fromOrderData).data;
    _book
      ..add(order, packageId: packageId, days: offerDays)
      ..useKey(idempotencyKey, id);
    return parsed;
  }

  /// The offer for [packageId] and [days] in the destination fixtures, or
  /// `null` when it isn't there. Throws like the server for
  /// [unknownPackage], and for an eSIM Access unlimited package (several
  /// per-day offers) without a valid [days].
  Future<_Offer?> _offer(int packageId, int? days) async {
    if (packageId == unknownPackage) {
      return _fixtures.fail('package_not_found');
    }
    for (final page in _pages) {
      final data = (await _fixtures.load(page))['data'] as Map<String, dynamic>;
      final offers = [
        for (final p in data['packages'] as List)
          if ((p as Map<String, dynamic>)['package_id'] == packageId) p,
      ];
      if (offers.isEmpty) continue;
      final destination = data['destination'] as Map<String, dynamic>;
      Map<String, dynamic> pick(List<String> keys) => {
        for (final key in keys) key: destination[key],
      };
      final short = pick(const ['code', 'slug', 'name', 'flag_url', 'type']);
      final forCheckout = pick(const [
        'slug',
        'type',
        'name',
        'name_alt',
        'flag_url',
      ]);
      if (offers.length == 1) {
        return _Offer(offers.single, short, forCheckout);
      }
      for (final offer in offers) {
        if (offer['days'] == days) {
          return _Offer(offer, short, forCheckout, perDay: true);
        }
      }
      return _fixtures.fail('days_required');
    }
    return null;
  }

  /// The `coupon` state for [code] from the coupon fixture.
  Future<Map<String, dynamic>> _couponState(String code) async {
    final variant = code == applyingCoupon || code == lastUseCoupon
        ? 'applied'
        : couponReasons[code] ?? 'coupon_invalid';
    final body = await _fixtures.load(
      'checkout_options_coupon.json',
      variant: variant,
    );
    final data = body['data'] as Map<String, dynamic>;
    final method = (data['methods'] as List).first as Map<String, dynamic>;
    return Map<String, dynamic>.from(method['coupon'] as Map);
  }

  Future<void> _signedIn() async {
    final phone = _signedInPhone();
    if (phone == null) await _fixtures.fail(ApiErrorCode.unauthenticated);
    if (MockAuthRepository.localDigits(phone) ==
        MockAuthRepository.suspendedPhone) {
      await _fixtures.fail(ApiErrorCode.accountSuspended);
    }
  }

  static String _e164(String phone) =>
      '+962${MockAuthRepository.localDigits(phone)}';

  static String _ymd(DateTime t) =>
      '${t.year}${t.month.toString().padLeft(2, '0')}'
      '${t.day.toString().padLeft(2, '0')}';
}

class _Offer {
  const _Offer(
    this.package,
    this.destination,
    this.checkoutDestination, {
    this.perDay = false,
  });

  /// An eSIM Access unlimited package: each `days` is its own offer.
  final bool perDay;

  /// The `Package` JSON.
  final Map<String, dynamic> package;

  /// The short `order.package.destination` JSON.
  final Map<String, dynamic> destination;

  /// The `destination` JSON of `GET /checkout/options`.
  final Map<String, dynamic> checkoutDestination;
}

/// The price lines for one package, as `DiscountService::forQuote()` would
/// give them, in JSON.
class _Quote {
  _Quote._({
    required this.original,
    required this.packageDiscount,
    required this.couponDiscount,
    required this.paymentDiscount,
    required this.paymentPercent,
    required this.total,
    required this.coupon,
    required this.hasDiscount,
  });

  factory _Quote.of(
    Map<String, dynamic> package, {
    required Map<String, dynamic>? coupon,
    required num paymentPercent,
  }) {
    final price = _amount(package['price']);
    final original = _amount(package['original_price']) ?? price!;
    var packageDiscount = _round(original - price!);
    var couponDiscount = 0.0;
    var state = coupon;
    if (coupon != null && coupon['applied'] == true) {
      final saving = _round(original * (coupon['percentage'] as num) / 100);
      if (saving > packageDiscount) {
        packageDiscount = 0;
        couponDiscount = saving;
      } else {
        state = {
          ...coupon,
          'applied': false,
          'reason': CouponReason.packageOfferBetter.wire,
        };
      }
    }
    final subtotal = original - packageDiscount - couponDiscount;
    final paymentDiscount = _round(subtotal * paymentPercent / 100);
    return _Quote._(
      original: _money(original),
      packageDiscount: _money(packageDiscount),
      couponDiscount: _money(couponDiscount),
      paymentDiscount: _money(paymentDiscount),
      paymentPercent: paymentDiscount > 0 ? paymentPercent : 0,
      total: _money(subtotal - paymentDiscount),
      coupon: state,
      hasDiscount: packageDiscount + couponDiscount + paymentDiscount > 0,
    );
  }

  final Map<String, dynamic> original;
  final Map<String, dynamic> packageDiscount;
  final Map<String, dynamic> couponDiscount;
  final Map<String, dynamic> paymentDiscount;
  final num paymentPercent;
  final Map<String, dynamic> total;
  final Map<String, dynamic>? coupon;
  final bool hasDiscount;

  Map<String, dynamic> get methodFields => {
    'original': original,
    'package_discount': packageDiscount,
    'coupon_discount': couponDiscount,
    'payment_discount': paymentDiscount,
    'payment_discount_percent': paymentPercent,
    'total': total,
  };

  static double? _amount(Object? money) =>
      money is Map ? (money['amount'] as num).toDouble() : null;

  /// Half up to 2 decimals, as the backend rounds prices.
  static double _round(num value) => (value * 100 + 1e-6).round() / 100;

  static Map<String, dynamic> _money(num amount) => {
    'amount': _round(amount),
    'currency': 'JOD',
  };
}

/// Calls the API.
class DioCheckoutRepository implements CheckoutRepository {
  DioCheckoutRepository(this._dio);

  final Dio _dio;

  @override
  Future<CheckoutOptions> options(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    final code = CheckoutRepository.normalizeCoupon(couponCode);
    try {
      final response = await _dio.get<Object?>(
        '/checkout/options',
        queryParameters: {
          'package_id': packageId,
          'days': ?days,
          'coupon_code': ?code,
        },
      );
      return ApiResponse.parse(
        response.data,
        CheckoutOptions.fromJson,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }

  @override
  Future<Order> createOrder(
    int packageId,
    int? days, {
    required String idempotencyKey,
    String? couponCode,
  }) async {
    final code = CheckoutRepository.normalizeCoupon(couponCode);
    try {
      final response = await _dio.post<Object?>(
        '/orders',
        data: {
          'package_id': packageId,
          'days': ?days,
          'payment_method': PaymentMethod.cliq.wire,
          'coupon_code': ?code,
        },
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      return ApiResponse.parse(
        response.data,
        Order.fromOrderData,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [CheckoutRepository] for the current [ApiMode].
final checkoutRepositoryProvider = Provider<CheckoutRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockCheckoutRepository(
      ref.watch(mockFixturesProvider),
      ref.watch(mockOrderBookProvider),
      signedInPhone: () => ref.read(sessionProvider).user?.phone,
      currentOrder: (id) async {
        final orders = ref.read(ordersRepositoryProvider);
        return orders is MockOrdersRepository ? orders.currentOrder(id) : null;
      },
    ),
    ApiMode.real => DioCheckoutRepository(ref.watch(dioProvider)),
  };
});
