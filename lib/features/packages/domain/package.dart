// A purchasable offer (API.md §2.3).

import 'dart:ui' show Locale;

import '../../../core/models/json_read.dart';
import '../../../core/models/money.dart';
import '../../../core/utils/package_title.dart';

/// `Package.type`, which is also the Data / Unlimited tab on 02 and 03.
enum PackageType {
  data('data'),
  unlimited('unlimited');

  const PackageType(this.wire);

  final String wire;

  /// The type for [value], or `null` when it's missing or unknown.
  static PackageType? tryParse(Object? value) {
    for (final type in values) {
      if (type.wire == value) return type;
    }
    return null;
  }
}

/// `Package.validity_starts`: when the days start counting.
enum ValidityStarts {
  onInstall('on_install'),
  onFirstUse('on_first_use');

  const ValidityStarts(this.wire);

  final String wire;

  /// The value for [value], or `null` when it's missing or unknown (the page
  /// then says nothing about it).
  static ValidityStarts? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

/// `Package.daily_cap`: the high-speed allowance of an unlimited package.
class DailyCap {
  const DailyCap({
    required this.dataGb,
    required this.dataMb,
    required this.afterCap,
    required this.perDay,
  });

  /// `null` when [json] isn't an object, or has no amount.
  static DailyCap? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    if (map == null) return null;
    final dataGb = readNum(map['data_gb']);
    final dataMb = readInt(map['data_mb']);
    if (dataGb == null && dataMb == null) return null;
    return DailyCap(
      dataGb: dataGb,
      dataMb: dataMb,
      afterCap: readNonEmptyString(map['after_cap']),
      perDay: map['period'] == 'day',
    );
  }

  final num? dataGb;
  final int? dataMb;

  /// The speed after the cap, for example "512 Kbps", or `null`.
  final String? afterCap;

  /// `period = "day"`. Only then does the app say "per day"; any other value
  /// (including Roamify's `null`) shows the cap without a period.
  final bool perDay;
}

/// One purchasable offer. eSIM Access unlimited packages come as one offer
/// per period, all with the same [packageId].
class Package {
  const Package({
    required this.offerId,
    required this.packageId,
    required this.type,
    required this.name,
    required this.days,
    required this.dataGb,
    required this.dataMb,
    required this.dailyCap,
    required this.price,
    required this.originalPrice,
    required this.bestValue,
    required this.popular,
    required this.speed,
    required this.operators,
    required this.topupSupported,
    required this.validityStarts,
    required this.coveredCountriesCount,
  });

  /// Parses a `Package`. Throws [FormatException] when `package_id`, `type`,
  /// `days` or `price` is missing or invalid, **including an unknown
  /// `type`**: the app can't place or sell such an offer, so lists skip it
  /// (see [readList]). Optional fields fall back to `null`, `false` or `[]`.
  factory Package.fromJson(Map<String, dynamic> json) {
    final packageId = readInt(json['package_id']);
    final type = PackageType.tryParse(json['type']);
    final days = readInt(json['days']);
    final price = readMoney(json['price']);
    if (packageId == null ||
        type == null ||
        days == null ||
        days <= 0 ||
        price == null) {
      throw FormatException('Invalid package: $json');
    }
    final unlimited = type == PackageType.unlimited;
    return Package(
      offerId:
          readNonEmptyString(json['offer_id']) ??
          (unlimited ? '$packageId:$days' : '$packageId'),
      packageId: packageId,
      type: type,
      name: readString(json['name']) ?? '',
      days: days,
      dataGb: unlimited ? null : readNum(json['data_gb']),
      dataMb: unlimited ? null : readInt(json['data_mb']),
      dailyCap: unlimited ? DailyCap.fromJsonOrNull(json['daily_cap']) : null,
      price: price,
      originalPrice: readMoney(json['original_price']),
      bestValue: readBool(json['best_value']),
      popular: readBool(json['popular']),
      speed: readNonEmptyString(json['speed']),
      operators: readStringList(json['operators']),
      topupSupported: readBool(json['topup_supported']),
      validityStarts: ValidityStarts.tryParse(json['validity_starts']),
      coveredCountriesCount: readInt(json['covered_countries_count']) ?? 1,
    );
  }

  /// A list key, unique within a destination.
  final String offerId;

  /// Sent to checkout together with [days].
  final int packageId;
  final PackageType type;

  /// The English name from the API; only a fallback for [title].
  final String name;
  final int days;

  /// `null` for unlimited.
  final num? dataGb;

  /// `null` for unlimited.
  final int? dataMb;

  /// Unlimited only, and `null` when the provider gives no cap.
  final DailyCap? dailyCap;

  /// After the package discount, before any payment-method discount.
  final Money price;

  /// The struck-through price, or `null` when there's no package discount.
  final Money? originalPrice;
  final bool bestValue;
  final bool popular;

  /// For example "4G/5G", or `null`.
  final String? speed;
  final List<String> operators;

  /// Not used in the MVP.
  final bool topupSupported;
  final ValidityStarts? validityStarts;
  final int coveredCountriesCount;

  bool get isUnlimited => type == PackageType.unlimited;

  /// Whether [originalPrice] is above [price], so the card strikes it
  /// through.
  bool get hasDiscount =>
      originalPrice != null &&
      originalPrice!.currency == price.currency &&
      originalPrice!.amount > price.amount;

  /// "تركيا • 5 GB • 7 أيام" / "Turkey • 5 GB • 7 days"
  /// (TASKS.md "Package titles"). Falls back to [name] when
  /// [destinationName] is missing.
  String title(String? destinationName, Locale locale) => PackageTitle.build(
    destinationName: destinationName,
    type: type.wire,
    dataGb: dataGb,
    dataMb: dataMb,
    days: days,
    name: name,
    locale: locale,
  );

  /// "5 GB", "500 MB" or "غير محدودة" / "Unlimited"; `null` for a data
  /// package with no amount.
  String? dataLabel(Locale locale) => PackageTitle.dataLabel(
    type: type.wire,
    dataGb: dataGb,
    dataMb: dataMb,
    locale: locale,
  );

  @override
  String toString() => 'Package($offerId, ${type.wire}, $days days, $price)';
}
