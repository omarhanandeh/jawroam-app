// The duration filter under the Data / Unlimited tabs of 02 and 03 (PLAN §3
// `DurationChips`): "الكل (5)", "7 أيام (2)", "15 يوم (1)"…

import 'package:flutter/material.dart';

import '../../features/packages/domain/package_offers.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../utils/package_title.dart';

/// A row of pills that scrolls sideways: "All" with [total], then one per
/// entry of [durations] with its count.
///
/// Stitch 02: 36px pills, 14px side padding, 8px apart, label 13/600 and
/// count 12/500. Unselected: white with a 1px `border`, `primary` label,
/// muted count. Selected: `primary` filled, white label, count white 75%.
/// Each pill takes a 48px-high tap area (PLAN §2.3).
///
/// [selected] is the selected number of days, or `null` for "All".
class DurationChips extends StatelessWidget {
  const DurationChips({
    super.key,
    required this.durations,
    required this.total,
    required this.selected,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  final List<DurationChip> durations;

  /// The number of packages in the tab, for the "All" chip.
  final int total;
  final int? selected;
  final ValueChanged<int?> onChanged;

  /// Padding around the scrolling row, for example the screen margin so
  /// the chips can scroll to the screen edge.
  final EdgeInsetsGeometry padding;

  /// The pill's height.
  static const double height = 36;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          _Chip(
            label: t.durationChipAll,
            count: total,
            selected: selected == null,
            onTap: () => onChanged(null),
          ),
          for (final d in durations) ...[
            const SizedBox(width: AppSpacing.sm),
            _Chip(
              label: PackageTitle.daysLabel(d.days, locale),
              count: d.count,
              selected: selected == d.days,
              onTap: () => onChanged(d.days),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final fg = selected ? colors.surface : colors.primary;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: t.durationChipLabel(label, t.packageOffersCount(count)),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: AppSpacing.minTouchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: DurationChips.height,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? colors.primary : colors.surface,
                borderRadius: AppRadius.rFull,
                border: Border.all(
                  color: selected ? colors.primary : colors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '($count)',
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: FontWeight.w500,
                      color: selected
                          ? colors.surface.withValues(alpha: 0.75)
                          : colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
