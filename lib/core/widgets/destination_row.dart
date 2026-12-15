// A destination in a list (PLAN §3 `DestinationRow`; Stitch 01, 01.1 and
// the regional plans on 02): a white row, at least 64px high, with radius 12, a flag or icon
// circle, the name (and for regions a "34 دولة" subtitle), an optional
// "الأكثر طلباً" badge, "من 3.00 د.أ" and a chevron.
//
// The frames disagree on the details (PLAN §1.3 "Stitch inconsistencies");
// this follows 01, with the flag circle from 01.1.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../models/money.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'flag_avatar.dart';
import 'price_text.dart';

class DestinationRow extends StatelessWidget {
  const DestinationRow({
    super.key,
    required this.leading,
    required this.name,
    this.subtitle,
    this.fromPrice,
    this.popular = false,
    this.onTap,
  });

  /// Usually a [FlagAvatar] of size [FlagSize.md].
  final Widget leading;
  final String name;

  /// For example "34 دولة" for a region.
  final String? subtitle;

  /// "من 3.00 د.أ"; hidden when `null`.
  final Money? fromPrice;

  /// Shows the "الأكثر طلباً" badge: after the name when both fit on one
  /// line, otherwise after the subtitle when both fit there, otherwise on a
  /// line of its own. Neither the name nor the subtitle is cut for it.
  final bool popular;
  final VoidCallback? onTap;

  /// The minimum height; a name on two lines makes the row taller.
  static const double height = 64;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final radius = BorderRadius.circular(AppRadius.lg);
    final price = fromPrice;

    final label = price == null
        ? name
        : t.destinationRowLabel(name, price.format(locale));

    final separator = locale.languageCode == 'ar' ? '، ' : ', ';
    return Semantics(
      button: onTap != null,
      label: [label, ?subtitle].join(separator),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(child: _Name(this)),
                  if (price != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      t.priceFrom,
                      style: AppTextStyles.bodyMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    PriceText(
                      price,
                      style: AppTextStyles.bodyMd.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  // Points to where the row leads: left in Arabic, right in
                  // English.
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Symbols.chevron_left
                        : Symbols.chevron_right,
                    size: 20,
                    color: colors.textMuted,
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

class _Name extends StatelessWidget {
  const _Name(this.row);

  final DestinationRow row;

  static const double _badgeGap = 6;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final subtitle = row.subtitle;
    final nameStyle = AppTextStyles.labelLg.copyWith(color: colors.textPrimary);
    // Long names wrap to a second line (the row grows past 64px) rather than
    // end in "…"; only a name longer than two lines is cut.
    final name = Text(
      row.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: nameStyle,
    );
    final subtitleStyle = AppTextStyles.labelMd.copyWith(
      fontWeight: FontWeight.w400,
      color: colors.textMuted,
    );
    final subtitleText = subtitle == null
        ? null
        : Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: subtitleStyle,
          );

    if (!row.popular) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [name, ?subtitleText],
      );
    }

    final badge = _PopularBadge(label: t.destinationPopularBadge);
    // The badge must never cut or wrap the name, nor cut the subtitle: it
    // sits after the name when both fit on one line, otherwise after the
    // subtitle when both fit there, and otherwise on a line of its own.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measure as `Text` paints: merged with the inherited style, which
        // carries the theme's font.
        final base = DefaultTextStyle.of(context).style;
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        final nameWidth = _textWidth(
          row.name,
          base.merge(nameStyle),
          scaler,
          direction,
        );
        final badgeWidth = _PopularBadge.widthOf(
          t.destinationPopularBadge,
          base,
          scaler,
          direction,
        );
        final inline =
            nameWidth + _badgeGap + badgeWidth <= constraints.maxWidth;
        final besideSubtitle =
            subtitle == null ||
            _textWidth(subtitle, base.merge(subtitleStyle), scaler, direction) +
                    _badgeGap +
                    badgeWidth <=
                constraints.maxWidth;
        if (inline) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(child: name),
                  const SizedBox(width: _badgeGap),
                  badge,
                ],
              ),
              ?subtitleText,
            ],
          );
        }
        if (!besideSubtitle) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [name, ?subtitleText, const SizedBox(height: 2), badge],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            name,
            const SizedBox(height: 2),
            Row(
              children: [
                if (subtitleText != null) ...[
                  Flexible(child: subtitleText),
                  const SizedBox(width: _badgeGap),
                ],
                // Only a very narrow line or a huge text scale gets here
                // without room; the badge label then ellipsizes.
                Flexible(child: badge),
              ],
            ),
          ],
        );
      },
    );
  }
}

double _textWidth(
  String text,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A small gold pill, like the "أفضل قيمة" badge on package cards (03).
class _PopularBadge extends StatelessWidget {
  const _PopularBadge({required this.label});

  final String label;

  static const _padding = EdgeInsets.symmetric(horizontal: 8, vertical: 1);
  static final _style = AppTextStyles.labelSm.copyWith(
    fontWeight: FontWeight.w700,
  );

  /// The badge's width on one line, label included.
  static double widthOf(
    String label,
    TextStyle base,
    TextScaler scaler,
    TextDirection direction,
  ) =>
      _textWidth(label, base.merge(_style), scaler, direction) +
      _padding.horizontal;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: _padding,
      decoration: BoxDecoration(
        color: colors.goldGlow,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _style.copyWith(color: colors.textPrimary),
      ),
    );
  }
}
