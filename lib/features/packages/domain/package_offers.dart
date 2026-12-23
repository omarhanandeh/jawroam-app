// Groups a destination's offers into the Data / Unlimited tabs and the
// filter chips of 02 and 03: by duration ("7 أيام (2)") or by data amount
// ("5 GB (2)"), as `filter_by` says (API.md §3.4).

import 'package.dart';

/// `filter_by` of `GET /destinations/{slug}`: how the chips group the
/// offers. It follows the destination's supplier (eSIM Access: volume,
/// Roamify: days); the provider itself stays hidden.
enum PackageFilterBy {
  /// One chip per data amount, from `data_mb`.
  volume('volume'),

  /// One chip per duration, from `days`.
  days('days');

  const PackageFilterBy(this.wire);

  final String wire;

  /// The grouping for [value]: [days] when it's missing or unknown, as the
  /// server does for a supplier it doesn't map.
  static PackageFilterBy parse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return days;
  }
}

/// One filter chip: a number of days or of MB, and how many offers in the
/// tab have it.
class PackageChip {
  const PackageChip({
    required this.by,
    required this.value,
    required this.count,
  });

  const PackageChip.days(int days, {required int count})
    : this(by: PackageFilterBy.days, value: days, count: count);

  const PackageChip.volume(int dataMb, {required int count})
    : this(by: PackageFilterBy.volume, value: dataMb, count: count);

  final PackageFilterBy by;

  /// Days for [PackageFilterBy.days], MB for [PackageFilterBy.volume].
  final int value;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is PackageChip &&
      other.by == by &&
      other.value == value &&
      other.count == count;

  @override
  int get hashCode => Object.hash(by, value, count);

  @override
  String toString() => 'PackageChip(${by.name} $value × $count)';
}

/// A destination's offers, split by tab. Keeps the API's order
/// (`type`, then `days`, then `price`) inside each tab.
class PackageOffers {
  PackageOffers(List<Package> packages, {this.filterBy = PackageFilterBy.days})
    : all = List.unmodifiable(packages),
      _byType = {
        for (final type in PackageType.values)
          type: List.unmodifiable(packages.where((p) => p.type == type)),
      };

  final List<Package> all;
  final Map<PackageType, List<Package>> _byType;

  /// The destination's `filter_by`.
  final PackageFilterBy filterBy;

  bool get isEmpty => all.isEmpty;

  /// The offers on [tab].
  List<Package> ofType(PackageType tab) => _byType[tab]!;

  /// The tabs that have at least one offer, Data first.
  List<PackageType> get tabs => [
    for (final type in PackageType.values)
      if (_byType[type]!.isNotEmpty) type,
  ];

  /// The tab to open first: Data when it has offers, otherwise Unlimited.
  /// `null` when there are no offers at all.
  PackageType? get initialTab {
    final available = tabs;
    return available.isEmpty ? null : available.first;
  }

  /// How the chips of [tab] group its offers: [filterBy] on Data. Unlimited
  /// offers have no data amount, so their tab always groups by days.
  PackageFilterBy groupingOf(PackageType tab) =>
      tab == PackageType.unlimited ? PackageFilterBy.days : filterBy;

  /// The chips for [tab]: one per distinct value of its [groupingOf],
  /// smallest first, each with the number of offers that have it. An offer
  /// without a data amount gets no volume chip; it shows under "All".
  List<PackageChip> chips(PackageType tab) {
    final by = groupingOf(tab);
    final counts = <int, int>{};
    for (final p in ofType(tab)) {
      final key = _keyOf(p, by);
      if (key != null) counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort();
    return [
      for (final k in keys) PackageChip(by: by, value: k, count: counts[k]!),
    ];
  }

  /// The offers on [tab], limited to the chip [value] (days or MB, by
  /// [groupingOf]) when one is selected.
  List<Package> filter(PackageType tab, {int? value}) {
    final offers = ofType(tab);
    if (value == null) return offers;
    final by = groupingOf(tab);
    return [
      for (final p in offers)
        if (_keyOf(p, by) == value) p,
    ];
  }

  /// The first offer of the package [packageId], for preselecting the
  /// package a banner links to. `null` when it isn't in the list.
  Package? firstOfPackage(int packageId) {
    for (final p in all) {
      if (p.packageId == packageId) return p;
    }
    return null;
  }

  /// [offer]'s chip value: its days, or its MB (from `data_mb`, else
  /// `data_gb`).
  static int? _keyOf(Package offer, PackageFilterBy by) => switch (by) {
    PackageFilterBy.days => offer.days,
    PackageFilterBy.volume =>
      offer.dataMb ??
          (offer.dataGb == null ? null : (offer.dataGb! * 1024).round()),
  };
}
