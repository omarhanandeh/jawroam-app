// The filter under the Data / Unlimited tabs of 02 and 03 (PLAN §3
// `DurationChips`): "الكل (5)", then a chip per duration ("7 أيام (2)",
// "15 يوم (1)"…) or, when `filter_by` is `volume` (API.md §3.4), per data
// amount ("1 GB", "3 GB"…, without a count).

import 'package:flutter/material.dart';

import '../../features/packages/domain/package_offers.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import '../utils/package_title.dart';
import 'pill_chip.dart';

/// A row of pills that scrolls sideways: "All" with [total], then one per
/// entry of [chips]: a duration with its count, or a data amount alone
/// ("1 GB", no count).
///
/// Stitch 02: [PillChip]s 8px apart.
///
/// [selected] is the selected chip's value (days or MB), or `null` for
/// "All".
class DurationChips extends StatelessWidget {
  const DurationChips({
    super.key,
    required this.chips,
    required this.total,
    required this.selected,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  final List<PackageChip> chips;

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
          for (final c in chips) ...[
            const SizedBox(width: AppSpacing.sm),
            _chip(
              t,
              _label(c, locale),
              // A data amount shows alone: "1 GB", not "1 GB (3)".
              c.by == PackageFilterBy.volume ? null : c.count,
              selected == c.value,
              c.value,
            ),
          ],
        ],
      ),
    );
  }

  /// "7 أيام", or "5 GB" / "500 MB", kept left-to-right in Arabic.
  static String _label(PackageChip chip, Locale locale) => switch (chip.by) {
    PackageFilterBy.days => PackageTitle.daysLabel(chip.value, locale),
    PackageFilterBy.volume => ltrIsolate(
      PackageTitle.dataLabel(
        type: 'data',
        dataGb: null,
        dataMb: chip.value,
        locale: locale,
      )!,
    ),
  };

  Widget _chip(
    AppLocalizations t,
    String label,
    int? count,
    bool isSelected,
    int? value,
  ) => PillChip(
    label: label,
    count: count,
    selected: isSelected,
    semanticsLabel: count == null
        ? label
        : t.durationChipLabel(label, t.packageOffersCount(count)),
    onTap: () => onChanged(value),
  );
}
