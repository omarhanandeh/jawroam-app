// The duration filter under the Data / Unlimited tabs of 02 and 03 (PLAN §3
// `DurationChips`): "الكل (5)", "7 أيام (2)", "15 يوم (1)"…

import 'package:flutter/material.dart';

import '../../features/packages/domain/package_offers.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../utils/package_title.dart';
import 'pill_chip.dart';

/// A row of pills that scrolls sideways: "All" with [total], then one per
/// entry of [durations] with its count.
///
/// Stitch 02: [PillChip]s 8px apart.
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
  static const double height = PillChip.height;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          _chip(t, t.durationChipAll, total, selected == null, null),
          for (final d in durations) ...[
            const SizedBox(width: AppSpacing.sm),
            _chip(
              t,
              PackageTitle.daysLabel(d.days, locale),
              d.count,
              selected == d.days,
              d.days,
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(
    AppLocalizations t,
    String label,
    int count,
    bool isSelected,
    int? days,
  ) => PillChip(
    label: label,
    count: count,
    selected: isSelected,
    semanticsLabel: t.durationChipLabel(label, t.packageOffersCount(count)),
    onTap: () => onChanged(days),
  );
}
