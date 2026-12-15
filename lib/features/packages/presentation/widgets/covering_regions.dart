// "باقات إقليمية بتشمل تركيا" on a country page (02): the regional and
// global plans that also cover the country (`covering_regions`, API.md
// §3.4), each opening its own page (03).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../store/domain/destination.dart';
import '../../../store/presentation/widgets/destination_tile.dart';

/// The heading (15/700) and the rows 8px apart (Stitch 02). Draws nothing
/// when [regions] is empty.
class CoveringRegions extends StatelessWidget {
  const CoveringRegions({
    super.key,
    required this.countryName,
    required this.regions,
  });

  final String countryName;
  final List<Destination> regions;

  @override
  Widget build(BuildContext context) {
    if (regions.isEmpty) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.coveringRegionsTitle(countryName),
            style: TextStyle(
              fontSize: 15,
              height: 22 / 15,
              fontWeight: FontWeight.w700,
              color: AppColors.of(context).primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final (i, region) in regions.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          DestinationTile(
            destination: region,
            onTap: () =>
                context.push(AppRoutes.destination(region.type, region.slug)),
          ),
        ],
      ],
    );
  }
}
