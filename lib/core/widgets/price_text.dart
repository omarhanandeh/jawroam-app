// A price (API.md §1.3) as "6.50 د.أ" / "6.50 JOD" with Western digits.
//
// As in Stitch (02, 04, 06), the price follows the text direction: in Arabic
// it reads from the right, number first, then "د.أ". The number itself is an
// LTR isolate, so its digits and a discount's minus sign keep their order.

import 'package:flutter/material.dart';

import '../models/money.dart';
import '../theme/app_colors.dart';

/// Shows [money] formatted for the current locale, or [missing] ("—")
/// when it's `null` (a legacy order without a price, API.md §2.4).
///
/// Set [negative] for a discount line ("-1.30 د.أ"), and [strikethrough]
/// for an original price next to a discounted one (muted and struck out
/// unless [style] sets a color). The app never computes prices: pass the
/// amounts the API returns.
class PriceText extends StatelessWidget {
  const PriceText(
    this.money, {
    super.key,
    this.style,
    this.negative = false,
    this.strikethrough = false,
    this.textAlign,
  });

  /// The text for a missing price.
  static const String missing = '—';

  final Money? money;
  final TextStyle? style;
  final bool negative;
  final bool strikethrough;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    var effective = DefaultTextStyle.of(context).style.merge(style);
    if (strikethrough) {
      final muted = style?.color ?? AppColors.of(context).textMuted;
      effective = effective.copyWith(
        decoration: TextDecoration.lineThrough,
        color: muted,
        decorationColor: muted,
      );
    }
    return Text(
      money?.format(locale, negative: negative, isolateNumber: true) ?? missing,
      style: effective,
      textAlign: textAlign,
      maxLines: 1,
      softWrap: false,
    );
  }
}
