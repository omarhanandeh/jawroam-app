// Groups a destination's offers into the Data / Unlimited tabs and the
// duration chips of 02 and 03 ("7 أيام (2)").

import 'package.dart';

/// One duration chip: a number of days and how many offers in the tab have
/// it.
class DurationChip {
  const DurationChip({required this.days, required this.count});

  final int days;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is DurationChip && other.days == days && other.count == count;

  @override
  int get hashCode => Object.hash(days, count);

  @override
  String toString() => 'DurationChip($days days × $count)';
}

/// A destination's offers, split by tab. Keeps the API's order
/// (`type`, then `days`, then `price`) inside each tab.
class PackageOffers {
  PackageOffers(List<Package> packages)
    : all = List.unmodifiable(packages),
      _byType = {
        for (final type in PackageType.values)
          type: List.unmodifiable(packages.where((p) => p.type == type)),
      };

  final List<Package> all;
  final Map<PackageType, List<Package>> _byType;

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

  /// The duration chips for [tab]: one per distinct `days`, shortest first,
  /// each with the number of offers that have it.
  List<DurationChip> durations(PackageType tab) {
    final counts = <int, int>{};
    for (final p in ofType(tab)) {
      counts[p.days] = (counts[p.days] ?? 0) + 1;
    }
    final days = counts.keys.toList()..sort();
    return [for (final d in days) DurationChip(days: d, count: counts[d]!)];
  }

  /// The offers on [tab], limited to [days] when a duration chip is
  /// selected.
  List<Package> filter(PackageType tab, {int? days}) {
    final offers = ofType(tab);
    if (days == null) return offers;
    return [
      for (final p in offers)
        if (p.days == days) p,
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
}
