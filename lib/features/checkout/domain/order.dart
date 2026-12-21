// An eSIM order as the app sees it (API.md §2.4). Shared by checkout (04b,
// 06, 06a) and My eSIMs (11.1, 11.1.1a/b/c).

import 'dart:ui' show Locale;

import '../../../core/models/json_read.dart';
import '../../../core/models/money.dart';
import '../../../core/models/order_status.dart';
import '../../../core/models/pagination.dart';
import '../../../core/utils/package_title.dart';
import '../../packages/domain/package.dart';
import '../../store/domain/destination.dart';

export '../../../core/models/order_status.dart';

/// `Order.payment_method` (API.md §2.4). Not the checkout's
/// `PaymentMethod`: an order can also be placed by an agent, and a value
/// this app doesn't know must never read as CliQ.
enum OrderPaymentMethod {
  cliq('cliq'),
  card('card'),

  /// Placed for the customer by an agent; no CliQ details.
  agent('agent'),

  /// A missing or unknown value; shows no CliQ details.
  other('other');

  const OrderPaymentMethod(this.wire);

  final String wire;

  static OrderPaymentMethod parse(Object? value) {
    for (final method in [cliq, card, agent]) {
      if (method.wire == value) return method;
    }
    return other;
  }
}

/// `Order.cancel_reason`, set only when `status = cancelled`.
enum CancelReason {
  /// An admin cancelled the CliQ order, for example because the transfer
  /// never arrived.
  rejected('rejected'),

  /// Any other cancellation, including a value this app doesn't know.
  cancelled('cancelled');

  const CancelReason(this.wire);

  final String wire;

  static CancelReason parse(Object? value) =>
      value == rejected.wire ? rejected : cancelled;
}

/// `Order.cliq.status`: the CliQ review state (`customer_status`).
enum CliqStatus {
  pending('pending'),
  approved('approved'),
  rejected('rejected');

  const CliqStatus(this.wire);

  final String wire;

  /// The status for [value], or `null` when it's missing or unknown.
  static CliqStatus? tryParse(Object? value) {
    for (final status in values) {
      if (status.wire == value) return status;
    }
    return null;
  }
}

/// `order.package.destination`: a short destination, without the list
/// fields of [Destination].
class OrderDestination {
  const OrderDestination({
    required this.code,
    required this.slug,
    required this.name,
    required this.flagUrl,
    required this.type,
  });

  /// `null` when [json] isn't an object or has no `name`.
  static OrderDestination? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final name = readNonEmptyString(map?['name']);
    if (map == null || name == null) return null;
    return OrderDestination(
      code: readString(map['code']) ?? '',
      slug: readNonEmptyString(map['slug']),
      name: name,
      flagUrl: readNonEmptyString(map['flag_url']),
      type: DestinationType.parse(map['type']),
    );
  }

  final String code;
  final String? slug;

  /// Localised by the API.
  final String name;
  final String? flagUrl;
  final DestinationType type;
}

/// `order.package`: the package snapshot saved at checkout.
class OrderPackage {
  const OrderPackage({
    required this.packageId,
    required this.type,
    required this.name,
    required this.dataGb,
    required this.dataMb,
    required this.days,
    required this.dailyCap,
    required this.destination,
  });

  factory OrderPackage.fromJson(Map<String, dynamic> json) {
    final type = PackageType.tryParse(json['type']);
    final unlimited = type == PackageType.unlimited;
    return OrderPackage(
      packageId: readInt(json['package_id']),
      type: type,
      name: readString(json['name']) ?? '',
      dataGb: unlimited ? null : readNum(json['data_gb']),
      dataMb: unlimited ? null : readInt(json['data_mb']),
      days: readInt(json['days']),
      dailyCap: unlimited ? DailyCap.fromJsonOrNull(json['daily_cap']) : null,
      destination: OrderDestination.fromJsonOrNull(json['destination']),
    );
  }

  final int? packageId;

  /// `null` when the API sent a type this app doesn't know; the title then
  /// reads it as a data package.
  final PackageType? type;

  /// The English name; only a fallback for [title].
  final String name;
  final num? dataGb;
  final int? dataMb;
  final int? days;
  final DailyCap? dailyCap;
  final OrderDestination? destination;

  bool get isUnlimited => type == PackageType.unlimited;

  /// "تركيا • 5 GB • 7 أيام" / "Turkey • 5 GB • 7 days", or [name] when
  /// there's no destination (TASKS.md "Package titles").
  String title(Locale locale) => PackageTitle.build(
    destinationName: destination?.name,
    type: (type ?? PackageType.data).wire,
    dataGb: dataGb,
    dataMb: dataMb,
    days: days,
    name: name,
    locale: locale,
  );
}

/// `order.cliq`: where and how to transfer (04b, 11.1.1a).
class CliqDetails {
  const CliqDetails({
    required this.paymentRef,
    required this.alias,
    required this.amount,
    required this.status,
  });

  /// `null` when [json] isn't an object, or misses the reference, alias or
  /// amount (the CliQ details can't be shown without them).
  static CliqDetails? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    if (map == null) return null;
    final paymentRef = readNonEmptyString(map['payment_ref']);
    final alias = readNonEmptyString(map['alias']);
    final amount = readMoney(map['amount']);
    if (paymentRef == null || alias == null || amount == null) return null;
    return CliqDetails(
      paymentRef: paymentRef,
      alias: alias,
      amount: amount,
      status: CliqStatus.tryParse(map['status']),
    );
  }

  /// 6 digits, written in the transfer note.
  final String paymentRef;

  /// Where the money is sent.
  final String alias;
  final Money amount;
  final CliqStatus? status;
}

/// `order.discount`: the breakdown the customer saw at checkout.
class OrderDiscount {
  const OrderDiscount({
    required this.couponCode,
    required this.original,
    required this.packageDiscount,
    required this.couponDiscount,
    required this.paymentDiscount,
  });

  /// `null` when [json] isn't an object or has no `original`. Missing
  /// discount amounts are 0.
  static OrderDiscount? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    if (map == null) return null;
    final original = readMoney(map['original']);
    if (original == null) return null;
    final zero = Money(0, original.currency);
    return OrderDiscount(
      couponCode: readNonEmptyString(map['coupon_code']),
      original: original,
      packageDiscount: readMoney(map['package_discount']) ?? zero,
      couponDiscount: readMoney(map['coupon_discount']) ?? zero,
      paymentDiscount: readMoney(map['payment_discount']) ?? zero,
    );
  }

  /// Labels the coupon line, or `null` when no coupon applied.
  final String? couponCode;

  /// The price before any discount.
  final Money original;
  final Money packageDiscount;
  final Money couponDiscount;
  final Money paymentDiscount;
}

/// `order.esim.install`.
class EsimInstall {
  const EsimInstall({
    required this.available,
    required this.lpa,
    required this.iosInstallUrl,
    required this.androidInstallUrl,
    required this.qrImageUrl,
    required this.shareUrl,
  });

  /// A missing or invalid `install` isn't available.
  factory EsimInstall.fromJson(Map<String, dynamic>? json) {
    final lpa = readNonEmptyString(json?['lpa']);
    return EsimInstall(
      // `available` is `lpa !== null` on the server; without an LPA there's
      // nothing to install, whatever the flag says.
      available: readBool(json?['available']) && lpa != null,
      lpa: lpa,
      iosInstallUrl: readNonEmptyString(json?['ios_install_url']),
      androidInstallUrl: readNonEmptyString(json?['android_install_url']),
      qrImageUrl: readNonEmptyString(json?['qr_image_url']),
      shareUrl: readNonEmptyString(json?['share_url']),
    );
  }

  /// `false` while the profile is being prepared: the app shows "being
  /// prepared" and polls.
  final bool available;
  final String? lpa;
  final String? iosInstallUrl;
  final String? androidInstallUrl;
  final String? qrImageUrl;
  final String? shareUrl;
}

/// `order.esim.usage`.
class EsimUsage {
  const EsimUsage({
    required this.usedBytes,
    required this.totalBytes,
    required this.remainingBytes,
    required this.unlimited,
    required this.updatedAt,
    this.daily,
  });

  /// `null` when [json] isn't an object or has no `used_bytes` (no reading
  /// yet: "usage not available yet").
  static EsimUsage? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final used = readInt(map?['used_bytes']);
    if (map == null || used == null) return null;
    final unlimited = readBool(map['unlimited']);
    return EsimUsage(
      usedBytes: used,
      totalBytes: unlimited ? null : readInt(map['total_bytes']),
      remainingBytes: unlimited ? null : readInt(map['remaining_bytes']),
      unlimited: unlimited,
      updatedAt: readDateTime(map['updated_at']),
      // Data eSIMs never have a daily counter (API.md §2.4).
      daily: unlimited ? EsimDailyUsage.fromJsonOrNull(map['daily']) : null,
    );
  }

  final int usedBytes;

  /// `null` for unlimited.
  final int? totalBytes;

  /// `null` for unlimited.
  final int? remainingBytes;
  final bool unlimited;

  /// "last updated", or `null`.
  final DateTime? updatedAt;

  /// Today's use against the daily cap, unlimited eSIMs only. The server
  /// sends `null` for every order for now (API.md §2.4, decided 2026-12-17);
  /// the app doesn't show it yet.
  final EsimDailyUsage? daily;

  /// The used share from 0 to 1, or `null` without a total.
  double? get usedFraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (usedBytes / total).clamp(0.0, 1.0);
  }
}

/// `order.esim.usage.daily`: today's use of an unlimited eSIM against its
/// daily high-speed cap.
class EsimDailyUsage {
  const EsimDailyUsage({
    required this.usedBytes,
    required this.capBytes,
    required this.remainingBytes,
    required this.capped,
    required this.afterCap,
  });

  /// `null` when [json] isn't an object, or has no `used_bytes` or
  /// `cap_bytes`.
  static EsimDailyUsage? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final used = readInt(map?['used_bytes']);
    final cap = readInt(map?['cap_bytes']);
    if (map == null || used == null || cap == null) return null;
    return EsimDailyUsage(
      usedBytes: used,
      capBytes: cap,
      remainingBytes: readInt(map['remaining_bytes']),
      capped: readBool(map['capped']),
      afterCap: readNonEmptyString(map['after_cap']),
    );
  }

  final int usedBytes;
  final int capBytes;
  final int? remainingBytes;

  /// `used_bytes ≥ cap_bytes`: the speed is [afterCap] until the cap renews.
  final bool capped;

  /// The speed after the cap, for example "512 Kbps", or `null`.
  final String? afterCap;
}

/// `order.esim`, set once the order succeeded.
class OrderEsim {
  const OrderEsim({
    required this.iccid,
    required this.activatedAt,
    required this.expiresAt,
    required this.install,
    required this.usage,
    this.canTopUp = false,
  });

  /// `null` when [json] isn't an object.
  static OrderEsim? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    if (map == null) return null;
    return OrderEsim(
      iccid: readNonEmptyString(map['iccid']),
      activatedAt: readDateTime(map['activated_at']),
      expiresAt: readDateTime(map['expires_at']),
      install: EsimInstall.fromJson(readMap(map['install'])),
      usage: EsimUsage.fromJsonOrNull(map['usage']),
      canTopUp: readBool(map['can_top_up']),
    );
  }

  final String? iccid;
  final DateTime? activatedAt;

  /// `null` until the eSIM is activated.
  final DateTime? expiresAt;
  final EsimInstall install;

  /// `null` until the first reading.
  final EsimUsage? usage;

  /// `esim.can_top_up`: the same eSIM can be topped up (API.md §2.4). In v1
  /// that's done on WhatsApp, so 11.1.1c offers "اشحن الشريحة"; a missing
  /// value reads as `false`.
  final bool canTopUp;
}

/// An order.
class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.cancelReason,
    required this.paymentMethod,
    required this.price,
    required this.createdAt,
    required this.paidAt,
    required this.package,
    required this.cliq,
    required this.discount,
    required this.esim,
  });

  /// Parses an `Order`. Throws [FormatException] when `id`, `order_number`
  /// or `package` is missing or invalid, so lists skip such a row. A
  /// missing `price` (legacy orders) reads as `null`.
  ///
  /// An unknown `status` reads as [OrderStatus.processing]: the order shows
  /// as being prepared, with no payment or install actions, and screens
  /// keep refreshing it.
  factory Order.fromJson(Map<String, dynamic> json) {
    final id = readInt(json['id']);
    final orderNumber = readNonEmptyString(json['order_number']);
    final price = readMoney(json['price']);
    final package = readMap(json['package']);
    if (id == null || orderNumber == null || package == null) {
      throw FormatException('Invalid order: $json');
    }
    final status =
        OrderStatus.tryParse(json['status']) ?? OrderStatus.processing;
    final paymentMethod = OrderPaymentMethod.parse(json['payment_method']);
    return Order(
      id: id,
      orderNumber: orderNumber,
      status: status,
      cancelReason: status == OrderStatus.cancelled
          ? CancelReason.parse(json['cancel_reason'])
          : null,
      paymentMethod: paymentMethod,
      price: price,
      createdAt: readDateTime(json['created_at']),
      paidAt: readDateTime(json['paid_at']),
      package: OrderPackage.fromJson(package),
      cliq: paymentMethod == OrderPaymentMethod.cliq
          ? CliqDetails.fromJsonOrNull(json['cliq'])
          : null,
      discount: OrderDiscount.fromJsonOrNull(json['discount']),
      esim: OrderEsim.fromJsonOrNull(json['esim']),
    );
  }

  /// Parses `{order: Order}`, the `data` of `GET /esims/{id}` and
  /// `POST /orders`.
  factory Order.fromOrderData(Map<String, dynamic> data) {
    final order = readMap(data['order']);
    if (order == null) throw FormatException('Missing order: $data');
    return Order.fromJson(order);
  }

  final int id;

  /// For example `JW-20261211-0042`; shown LTR.
  final String orderNumber;
  final OrderStatus status;

  /// Set only when [status] is [OrderStatus.cancelled].
  final CancelReason? cancelReason;

  /// A missing or unknown value is [OrderPaymentMethod.other].
  final OrderPaymentMethod paymentMethod;

  /// What the customer pays; `null` for legacy orders without a price
  /// (shown as "—").
  final Money? price;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final OrderPackage package;

  /// Set only for [OrderPaymentMethod.cliq] orders with complete details.
  final CliqDetails? cliq;

  /// `null` when the order wasn't discounted.
  final OrderDiscount? discount;

  /// `null` until the order succeeded.
  final OrderEsim? esim;

  /// The package price before discounts: `discount.original`, or [price]
  /// when there's no discount (`null` when neither is known).
  Money? get originalPrice => discount?.original ?? price;

  /// [OrderPackage.title].
  String title(Locale locale) => package.title(locale);

  /// Whether the install data is ready (`esim.install.available`).
  bool get installAvailable => esim?.install.available ?? false;

  @override
  String toString() => 'Order($id, $orderNumber, ${status.wire})';
}

/// `data` of `GET /esims` (API.md §6.4): one page of orders, newest first.
class OrderPage {
  const OrderPage({required this.items, required this.pagination});

  /// Rows that don't parse are skipped. Throws [FormatException] when
  /// `pagination` is missing or invalid.
  factory OrderPage.fromJson(Map<String, dynamic> json) {
    final pagination = readMap(json['pagination']);
    if (pagination == null) {
      throw FormatException('Missing pagination: $json');
    }
    return OrderPage(
      items: readList(json['items'], Order.fromJson),
      pagination: Pagination.fromJson(pagination),
    );
  }

  final List<Order> items;
  final Pagination pagination;
}
