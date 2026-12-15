// A `Destination` (API.md §2.2) as a `DestinationRow` with its flag: what
// the lists on 01 and 01.1 and the regional plans on 02 show.

import 'package:flutter/material.dart';

import '../../../../core/utils/bidi.dart';
import '../../../../core/widgets/destination_row.dart';
import '../../../../core/widgets/flag_avatar.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/destination.dart';

/// The flag of [destination]: its `flag_url` (or emoji flag from `code`) for
/// a country, the region or globe icon for regions and global, which have
/// no flag.
FlagAvatar destinationFlag(
  Destination destination, {
  double size = FlagSize.md,
}) {
  return switch (destination.type) {
    DestinationType.country => FlagAvatar(
      url: destination.flagUrl,
      code: destination.code,
      size: size,
    ),
    DestinationType.region => FlagAvatar(
      icon: FlagAvatar.regionIcon,
      size: size,
    ),
    DestinationType.global => FlagAvatar(
      icon: FlagAvatar.globalIcon,
      size: size,
    ),
  };
}

class DestinationTile extends StatelessWidget {
  const DestinationTile({
    super.key,
    required this.destination,
    this.showPopularBadge = false,
    this.showAltName = false,
    this.onTap,
  });

  final Destination destination;

  /// Shows "الأكثر طلباً" when the destination `is_popular`. Off on the
  /// Store's "most popular" list (01), where every row is popular.
  final bool showPopularBadge;

  /// Puts the name in the other language (`name_alt`) first on the second
  /// line: "Turkey", or "Europe • 42 دولة" for a region. On 01.1 only.
  final bool showAltName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final count = destination.countriesCount;
    final altName = showAltName ? destination.nameAlt : null;
    final parts = [
      if (altName != null) autoIsolate(altName),
      if (destination.type.isRegionLike && count != null && count > 0)
        AppLocalizations.of(context)!.destinationCountriesCount(count),
    ];
    return DestinationRow(
      leading: destinationFlag(destination),
      name: destination.name,
      subtitle: parts.isEmpty ? null : parts.join(' • '),
      fromPrice: destination.fromPrice,
      popular: showPopularBadge && destination.isPopular,
      onTap: onTap,
    );
  }
}
