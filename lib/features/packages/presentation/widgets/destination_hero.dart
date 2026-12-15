// The `HeroStrip` of a destination page (02, 03), built from
// `GET /destinations/{slug}` (API.md §3.4): the destination's photo, flag
// and names, the operators of its packages (countries) or its country count
// (regions and global), and glass chips: "تبدأ عند أول استخدام" when every
// package starts on first use, then the speeds.

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/flag_avatar.dart';
import '../../../../core/widgets/glass_chip.dart';
import '../../../../core/widgets/hero_strip.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../store/domain/destination.dart';
import '../../domain/destination_details.dart';
import '../../domain/package.dart';

/// The operators of [packages], each once (case ignored), in the order
/// they first appear.
List<String> heroOperators(Iterable<Package> packages) {
  final seen = <String>{};
  return [
    for (final package in packages)
      for (final raw in package.operators)
        if (raw.trim() case final name
            when name.isNotEmpty && seen.add(name.toLowerCase()))
          name,
  ];
}

/// The `speed` values of [packages] ("4G/5G"), each once, in order.
List<String> heroSpeeds(Iterable<Package> packages) {
  final seen = <String>{};
  return [
    for (final package in packages)
      if (package.speed?.trim() case final speed?
          when speed.isNotEmpty && seen.add(speed.toLowerCase()))
        speed,
  ];
}

/// Whether every one of [packages] starts counting its days on first use
/// (`validity_starts = on_first_use`, API.md §2.3). `false` when there are
/// none, or when any is `on_install` or unknown: the hero can't promise it
/// for the whole destination then.
bool heroStartsOnFirstUse(Iterable<Package> packages) =>
    packages.isNotEmpty &&
    packages.every((p) => p.validityStarts == ValidityStarts.onFirstUse);

class DestinationHero extends StatelessWidget {
  const DestinationHero({super.key, required this.details});

  final DestinationDetails details;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final destination = details.destination;
    final isCountry = destination.type == DestinationType.country;
    final count = destination.countriesCount ?? details.coveredCountries.length;

    return HeroStrip(
      name: destination.name,
      nameAlt: destination.nameAlt,
      imageUrl: destination.imageUrl,
      flagUrl: isCountry ? destination.flagUrl : null,
      flagCode: isCountry ? destination.code : null,
      icon: switch (destination.type) {
        DestinationType.country => null,
        DestinationType.region => FlagAvatar.regionIcon,
        DestinationType.global => FlagAvatar.globalIcon,
      },
      operators: isCountry ? heroOperators(details.packages) : const [],
      countriesCount: isCountry ? null : count,
      chips: [
        if (heroStartsOnFirstUse(details.packages))
          GlassChip(
            label: t.heroChipStartsOnFirstUse,
            dot: AppColors.of(context).success,
          ),
        for (final speed in heroSpeeds(details.packages))
          GlassChip(label: speed, ltr: true),
      ],
    );
  }
}
