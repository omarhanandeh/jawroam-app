// A selectable package on 02 and 03 (PLAN §3 `PackageCard`): the data
// amount or "غير محدودة ∞", how long it's valid, the high-speed cap of an
// unlimited package, the price (with the original price struck through) and
// the gold "best value" badge.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../features/packages/domain/package.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import '../utils/package_title.dart';
import 'best_value_badge.dart';
import 'price_text.dart';

/// One offer in the package list.
///
/// Stitch 02: at least 72px high, radius 12, 16 × 12 padding, a 1px
/// `border` on white; selected, a 2px `accent` border on `selectedTint`
/// with a filled `check_circle` after the data amount (PLAN §0 #5; 03 draws
/// it in cyanLight before the amount).
///
/// - Line 1: "5 GB" / "500 MB" (LTR, 16/700), or "غير محدودة ∞".
/// - Line 2 (12, muted): "صالحة 7 أيام", then for an unlimited package its
///   cap: "1 GB بسرعة عالية يومياً، بعدها 512 Kbps". "يومياً" appears only
///   when `daily_cap.period = "day"` (API.md §2.3).
/// - The end side: the price (16/700) under the original price struck
///   through (12, muted) when there is one.
/// - `best_value`: the [BestValueBadge] above the top edge. The card then
///   reserves [BestValueBadge.overhang] above itself, so the badge never
///   covers the card before it.
class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.package,
    this.selected = false,
    this.onTap,
  });

  final Package package;
  final bool selected;
  final VoidCallback? onTap;

  /// The second line: validity, then the cap of an unlimited package.
  static String subtitle(Package package, AppLocalizations t, Locale locale) {
    final parts = [
      t.packageCardValidity(PackageTitle.daysLabel(package.days, locale)),
    ];
    final cap = package.type == PackageType.unlimited ? package.dailyCap : null;
    final capLine = cap == null ? null : capText(cap, t, locale);
    if (capLine != null) parts.add(capLine);
    return parts.join(' • ');
  }

  /// The daily cap of an unlimited package: "1 GB بسرعة عالية يومياً،
  /// بعدها 512 Kbps". "يومياً" only when `period = "day"`; no "بعدها" part
  /// without `after_cap`. `null` when the cap has no amount. Shared with the
  /// usage block of 11.1.1c, so both say it the same way.
  static String? capText(DailyCap cap, AppLocalizations t, Locale locale) {
    final capData = PackageTitle.dataLabel(
      type: 'data',
      dataGb: cap.dataGb,
      dataMb: cap.dataMb,
      locale: locale,
    );
    if (capData == null) return null;
    final data = ltrIsolate(_keepTogether(capData));
    final high = cap.perDay
        ? t.packageCardCapDaily(data)
        : t.packageCardCap(data);
    final after = cap.afterCap?.trim();
    return after == null || after.isEmpty
        ? high
        : t.packageCardCapThen(high, ltrIsolate(_keepTogether(after)));
  }

  /// [value] with no-break spaces, so "512 Kbps" or "1 GB" never wraps
  /// in the middle.
  static String _keepTogether(String value) => value.replaceAll(' ', '\u00A0');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final unlimited = package.type == PackageType.unlimited;
    final data = unlimited
        ? t.packageCardUnlimited
        : PackageTitle.dataLabel(
                type: package.type.wire,
                dataGb: package.dataGb,
                dataMb: package.dataMb,
                locale: locale,
              ) ??
              package.name;
    final original = package.originalPrice;
    final primaryText = TextStyle(
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w700,
      color: colors.primary,
    );

    final content = Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      data,
                      textDirection: unlimited ? null : TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: primaryText,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Symbols.check_circle,
                      fill: 1,
                      size: 18,
                      color: colors.accent,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle(package, t, locale),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w400,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (original != null)
              PriceText(
                original,
                strikethrough: true,
                style: const TextStyle(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            PriceText(package.price, style: primaryText),
          ],
        ),
      ],
    );

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(
        color: selected ? colors.selectedTint : colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(
          color: selected ? colors.accent : colors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.rLg,
          child: Padding(
            // The 2px border takes 1px more than the 1px one: keep the
            // content still when the selection changes.
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 15 : 16,
              vertical: selected ? 11 : 12,
            ),
            // Centred in the 72px minimum, never stretched past it.
            child: Center(heightFactor: 1, child: content),
          ),
        ),
      ),
    );

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: package.bestValue
            ? Padding(
                padding: const EdgeInsets.only(top: BestValueBadge.overhang),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    card,
                    const PositionedDirectional(
                      top: -BestValueBadge.overhang,
                      start: 12,
                      child: BestValueBadge(),
                    ),
                  ],
                ),
              )
            : card,
      ),
    );
  }
}
