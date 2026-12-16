// A radio-style option card (PLAN §3), from Stitch 10.1.1 (OTP channel),
// 11.3 (language) and 04 (payment methods).

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// How a [SelectableOptionCard] marks its state on the end side.
enum OptionIndicator {
  /// A 20px radio (10.1.1, 04).
  radio,

  /// A `check_circle` shown only when selected (11.3).
  check,
}

/// One choice in a single-select list.
///
/// Selected: a 2px `accent` border on `selectedTint` (#F0FDFA). Not
/// selected: a 1px `border` on white. [body] shows under the row only while
/// selected (the CliQ details in 04). A card with [enabled] `false` is dimmed
/// and can't be tapped; put the reason in [subtitle].
class SelectableOptionCard extends StatelessWidget {
  const SelectableOptionCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.badge,
    this.body,
    this.indicator = OptionIndicator.radio,
    this.enabled = true,
    this.titleDirection,
    this.minHeight = 56,
  });

  /// The title, already translated.
  final String title;
  final bool selected;
  final VoidCallback? onTap;
  final String? subtitle;

  /// A widget on the start side, such as a 40px tinted icon circle.
  final Widget? leading;

  /// A small green pill after the title ("مُستحسن", "الأسرع", "-5%").
  final String? badge;

  /// Shown under the row while selected.
  final Widget? body;

  final OptionIndicator indicator;
  final bool enabled;

  /// Forces the title's direction, for example LTR for "English" in 11.3.
  final TextDirection? titleDirection;

  /// The card's minimum height: 56, or 72 for the cards with a subtitle
  /// and a 40px leading circle (10.1.1).
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final active = enabled && onTap != null;

    final row = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    textDirection: titleDirection,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (badge != null) _Badge(badge!),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: AppTextStyles.bodyMd.copyWith(
                    fontSize: 13,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        _Indicator(indicator: indicator, selected: selected),
      ],
    );

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: BoxConstraints(minHeight: minHeight),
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
          onTap: active ? onTap : null,
          borderRadius: AppRadius.rLg,
          child: Padding(
            // The 2px border takes 1px more than the 1px one: keep the
            // content still when the selection changes.
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 15 : 16,
              vertical: selected ? 11 : 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                if (selected && body != null) ...[
                  const SizedBox(height: 12),
                  body!,
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: active,
      child: Opacity(opacity: enabled ? 1 : 0.5, child: card),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.successSurface,
        borderRadius: AppRadius.rFull,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          text,
          style: AppTextStyles.labelSm.copyWith(
            color: colors.successText,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({required this.indicator, required this.selected});

  final OptionIndicator indicator;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (indicator == OptionIndicator.check) {
      return SizedBox.square(
        dimension: 22,
        child: selected
            ? Icon(
                Symbols.check_circle,
                key: const ValueKey('optionCheck'),
                size: 22,
                fill: 1,
                color: colors.accent,
              )
            : null,
      );
    }
    return Container(
      key: const ValueKey('optionRadio'),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? colors.accent : colors.outlineVariant,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              key: const ValueKey('optionRadioDot'),
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
              ),
            )
          : null,
    );
  }
}
