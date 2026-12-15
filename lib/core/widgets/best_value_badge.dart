// The gold "أفضل قيمة" pill on a package card (PLAN §3 `BestValueBadge`,
// Stitch 02 / 03).

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// `gold` pill with 10/700 `primary` text, 8px side padding and 2px top and
/// bottom, and a faint shadow. [PackageCard] places it [overhang] above its
/// top edge, 12px in from the start.
class BestValueBadge extends StatelessWidget {
  const BestValueBadge({super.key});

  /// How far the badge sits above the card's top edge (`-top-2.5`).
  static const double overhang = 10;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.gold,
        borderRadius: AppRadius.rFull,
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        AppLocalizations.of(context)!.bestValueBadge,
        maxLines: 1,
        style: TextStyle(
          fontSize: 10,
          height: 14 / 10,
          fontWeight: FontWeight.w700,
          color: colors.primary,
        ),
      ),
    );
  }
}
