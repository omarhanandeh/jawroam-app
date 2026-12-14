// The sticky footer with the main action (PLAN §3, Stitch 02 and 04):
// white, top border, footer shadow, safe-area aware.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../models/money.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'price_text.dart';

/// A bar pinned to the bottom of a screen, usually as
/// `Scaffold.bottomNavigationBar`.
///
/// With a [total], the total label ([totalLabel], default "الإجمالي" /
/// "Total") and price sit on the start side and [cta] on the end side, as in
/// 04. Without one, [cta] fills the width, as in 02. An optional [footnote]
/// (04: lock icon + "دفع آمن ومشفّر") is centred under the row.
class StickyCtaBar extends StatelessWidget {
  const StickyCtaBar({
    super.key,
    required this.cta,
    this.total,
    this.totalLabel,
    this.footnote,
  });

  /// The action, usually an `AppButton`. It's given the remaining width.
  final Widget cta;

  final Money? total;
  final String? totalLabel;
  final Widget? footnote;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final total = this.total;

    final Widget row;
    if (total == null) {
      row = SizedBox(width: double.infinity, child: cta);
    } else {
      row = Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                totalLabel ?? AppLocalizations.of(context)!.ctaTotal,
                style: AppTextStyles.labelSm.copyWith(color: colors.textMuted),
              ),
              PriceText(
                total,
                style: AppTextStyles.headlineLg.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: cta),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
        boxShadow: AppShadows.of(context).stickyFooter,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.stickyCtaPadding,
            12,
            AppSpacing.stickyCtaPadding,
            AppSpacing.stickyCtaPadding,
          ),
          child: footnote == null
              ? row
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    row,
                    const SizedBox(height: 10),
                    DefaultTextStyle.merge(
                      style: AppTextStyles.labelSm.copyWith(
                        color: colors.textMuted,
                      ),
                      child: IconTheme.merge(
                        data: IconThemeData(size: 14, color: colors.textMuted),
                        child: footnote!,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
