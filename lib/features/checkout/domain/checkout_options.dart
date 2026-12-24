// `data` of `GET /checkout/options` (API.md §6.1): the price breakdown per
// payment method on 04, with the optional promo code.

import '../../../core/models/json_read.dart';
import '../../../core/models/money.dart';
import '../../../core/models/order_status.dart';
import '../../packages/domain/package.dart';
import '../../store/domain/destination.dart';

/// A payment method (`methods[].method`, `Order.payment_method`).
enum PaymentMethod {
  cliq('cliq'),

  /// Post-MVP, behind `features.card_payment`.
  card('card');

  const PaymentMethod(this.wire);

  final String wire;

  /// The method for [value], or `null` when it's missing or unknown.
  static PaymentMethod? tryParse(Object? value) {
    for (final method in values) {
      if (method.wire == value) return method;
    }
    return null;
  }
}

/// `methods[].unavailable_reason`. The CliQ card is shown disabled with a
/// message for its reason; no reason hides it (PLAN §0.1).
enum UnavailableReason {
  cliqUnavailable('cliq_unavailable'),
  cliqJordanOnly('cliq_jordan_only'),
  cliqJordanPackage('cliq_jordan_package'),
  packageNotSupported('package_not_supported'),
  cliqDisabled('cliq_disabled'),
  cliqDailyLimit('cliq_daily_limit'),

  /// A reason this app version doesn't know, or none sent with
  /// `available: false`. Shown with a generic message.
  unknown('unknown');

  const UnavailableReason(this.wire);

  final String wire;

  /// The reason for [value]; an unknown value is [unknown].
  static UnavailableReason parse(Object? value) {
    for (final reason in values) {
      if (reason != unknown && reason.wire == value) return reason;
    }
    return unknown;
  }
}

/// Why a promo code wasn't applied (`coupon.reason`, API.md §6.1). The
/// first six are also the 422 `error_code`s of `POST /orders` (§6.2).
enum CouponReason {
  invalid('coupon_invalid'),
  expired('coupon_expired'),
  usedUp('coupon_used_up'),
  customerLimit('coupon_customer_limit'),
  notForPackage('coupon_not_for_package'),
  notForPaymentMethod('coupon_not_for_payment_method'),
  packageOfferBetter('coupon_package_offer_better'),
  noSaving('coupon_no_saving'),
  belowMinimumPrice('coupon_below_minimum_price'),

  /// A reason this app version doesn't know. Shown as a generic "can't be
  /// used" message.
  unknown('unknown');

  const CouponReason(this.wire);

  final String wire;

  /// The reason for [value]; an unknown value is [unknown].
  static CouponReason parse(Object? value) {
    final reason = tryParse(value);
    return reason ?? unknown;
  }

  /// The reason for [value], or `null` when it's not a known coupon reason,
  /// for example to tell whether a `POST /orders` `error_code` is a coupon
  /// error.
  static CouponReason? tryParse(Object? value) {
    for (final reason in values) {
      if (reason != unknown && reason.wire == value) return reason;
    }
    return null;
  }

  /// The code is valid but another price won: worded as information, not as
  /// an error (TASKS T-3.6).
  bool get isInformational =>
      this == packageOfferBetter ||
      this == noSaving ||
      this == belowMinimumPrice;
}

/// The promo code's state for one method (`methods[].coupon`).
class CouponState {
  const CouponState({
    required this.applied,
    required this.reason,
    required this.percentage,
    required this.reducedByFloor,
  });

  /// `null` when [json] isn't an object (no code was sent).
  static CouponState? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    if (map == null) return null;
    final applied = readBool(map['applied']);
    return CouponState(
      applied: applied,
      reason: applied ? null : CouponReason.parse(map['reason']),
      percentage: readNum(map['percentage']),
      reducedByFloor: readBool(map['reduced_by_floor']),
    );
  }

  final bool applied;

  /// `null` when [applied]; otherwise always set ([CouponReason.unknown]
  /// when the server sent none or one this app doesn't know).
  final CouponReason? reason;

  /// The coupon's percentage, or `null`.
  final num? percentage;

  /// The minimum price cut the coupon's saving.
  final bool reducedByFloor;
}

/// The customer's CliQ order that used up today's limit, while it's still
/// open: `methods[].open_order` with `cliq_daily_limit` (API.md §6.1), and
/// the `data` of `POST /orders`' 429 `cliq_daily_limit` (§6.2). The app
/// offers to open it, so the customer gets back to the transfer details.
class OpenOrderRef {
  const OpenOrderRef({required this.orderId, required this.status});

  /// `null` when [json] isn't an object or has no `order_id`: there's
  /// nothing to open (today's order was cancelled, failed or delivered, or
  /// belongs to a deleted account).
  static OpenOrderRef? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final id = readInt(map?['order_id']);
    if (map == null || id == null || id <= 0) return null;
    return OpenOrderRef(
      orderId: id,
      status: OrderStatus.tryParse(map['status']),
    );
  }

  /// The id `GET /esims/{id}` takes.
  final int orderId;

  /// `awaiting_payment` or `processing`; `null` for a value this app
  /// doesn't know.
  final OrderStatus? status;

  @override
  bool operator ==(Object other) =>
      other is OpenOrderRef &&
      other.orderId == orderId &&
      other.status == status;

  @override
  int get hashCode => Object.hash(orderId, status);

  @override
  String toString() => 'OpenOrderRef($orderId, ${status?.wire})';
}

/// One payment method on 04, with its price breakdown.
class PaymentMethodOption {
  const PaymentMethodOption({
    required this.method,
    required this.available,
    required this.unavailableReason,
    required this.original,
    required this.packageDiscount,
    required this.couponDiscount,
    required this.paymentDiscount,
    required this.paymentDiscountPercent,
    required this.total,
    required this.coupon,
    this.openOrder,
  });

  /// Throws [FormatException] when `method` is unknown or `total` is
  /// missing: the app can't offer such a method, so [CheckoutOptions] skips
  /// it. A missing `original` is the `total`, and missing discounts are 0.
  factory PaymentMethodOption.fromJson(Map<String, dynamic> json) {
    final method = PaymentMethod.tryParse(json['method']);
    final total = readMoney(json['total']);
    if (method == null || total == null) {
      throw FormatException('Invalid payment method: $json');
    }
    final zero = Money(0, total.currency);
    final available = readBool(json['available']);
    final reason = available
        ? null
        : UnavailableReason.parse(json['unavailable_reason']);
    return PaymentMethodOption(
      method: method,
      available: available,
      unavailableReason: reason,
      openOrder: reason == UnavailableReason.cliqDailyLimit
          ? OpenOrderRef.fromJsonOrNull(json['open_order'])
          : null,
      original: readMoney(json['original']) ?? total,
      packageDiscount: readMoney(json['package_discount']) ?? zero,
      couponDiscount: readMoney(json['coupon_discount']) ?? zero,
      paymentDiscount: readMoney(json['payment_discount']) ?? zero,
      paymentDiscountPercent: readNum(json['payment_discount_percent']) ?? 0,
      total: total,
      coupon: CouponState.fromJsonOrNull(json['coupon']),
    );
  }

  final PaymentMethod method;

  /// Only `true` for a real JSON `true`.
  final bool available;

  /// `null` when [available]; otherwise always set.
  final UnavailableReason? unavailableReason;

  /// Today's open CliQ order, only with
  /// [UnavailableReason.cliqDailyLimit] and when there's one to open.
  final OpenOrderRef? openOrder;

  /// The package price before any discount ("سعر الباقة").
  final Money original;
  final Money packageDiscount;
  final Money couponDiscount;
  final Money paymentDiscount;

  /// For the method's discount badge, for example 5 ("-5%"); 0 when none.
  final num paymentDiscountPercent;

  /// What the customer pays.
  final Money total;

  /// `null` when no code was sent.
  final CouponState? coupon;

  /// Whether the promo code was applied to this method.
  bool get couponApplied => coupon?.applied ?? false;
}

/// The checkout page's data.
/// `destination` of the options: the package's destination, for the order
/// summary's name and flag.
class CheckoutDestination {
  const CheckoutDestination({
    required this.slug,
    required this.type,
    required this.name,
    this.nameAlt,
    this.flagUrl,
  });

  /// `null` when [json] isn't an object or has no `name`.
  static CheckoutDestination? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final name = readNonEmptyString(map?['name']);
    if (map == null || name == null) return null;
    return CheckoutDestination(
      slug: readNonEmptyString(map['slug']),
      type: DestinationType.parse(map['type']),
      name: name,
      nameAlt: readNonEmptyString(map['name_alt']),
      flagUrl: readNonEmptyString(map['flag_url']),
    );
  }

  final String? slug;
  final DestinationType type;

  /// In the request's language.
  final String name;

  /// The name in the other language.
  final String? nameAlt;

  /// `null` for regions.
  final String? flagUrl;
}

class CheckoutOptions {
  const CheckoutOptions({
    required this.package,
    required this.methods,
    required this.couponCode,
    required this.contactPhone,
    this.destination,
  });

  /// Throws [FormatException] when `package` is missing or invalid. Methods
  /// the app doesn't know are skipped.
  factory CheckoutOptions.fromJson(Map<String, dynamic> json) {
    final packageJson = readMap(json['package']);
    if (packageJson == null) {
      throw FormatException('Invalid checkout options: $json');
    }
    return CheckoutOptions(
      package: Package.fromJson(packageJson),
      methods: readList(json['methods'], PaymentMethodOption.fromJson),
      couponCode: readNonEmptyString(readMap(json['coupon'])?['code']),
      contactPhone: readNonEmptyString(readMap(json['contact'])?['phone']),
      destination: CheckoutDestination.fromJsonOrNull(json['destination']),
    );
  }

  /// The package for this `package_id` and `days`.
  final Package package;
  final List<PaymentMethodOption> methods;

  /// The normalised promo code (`coupon.code`), or `null` when none was
  /// sent.
  final String? couponCode;

  /// The read-only WhatsApp number on 04 (E.164), or `null`.
  final String? contactPhone;

  /// The package's destination, or `null` from a server that doesn't send
  /// it yet (the page then falls back to `?slug=`).
  final CheckoutDestination? destination;

  /// The option for [method], or `null` when it isn't offered.
  PaymentMethodOption? option(PaymentMethod method) {
    for (final option in methods) {
      if (option.method == method) return option;
    }
    return null;
  }

  /// The CliQ option, or `null`.
  PaymentMethodOption? get cliq => option(PaymentMethod.cliq);

  /// Whether any method can be paid with. When none can, 04 shows an error
  /// state with WhatsApp.
  bool get hasAvailableMethod => methods.any((m) => m.available);
}
