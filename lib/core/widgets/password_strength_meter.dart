// The password strength meter (PLAN §3), from Stitch 10.3: 4 bars, then the
// level with its icon at the start and a tip at the end.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'password_field.dart';

export 'password_field.dart' show PasswordRules, PasswordStrength;

/// Shows how strong [password] is ([PasswordRules.strength]).
///
/// The 4 bars fill one per point of [PasswordRules.score], in the level's
/// colour: weak `error`, medium `warning`, strong `secondary` (teal). With
/// nothing typed the bars are empty and the label row is hidden.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  static const double barHeight = 6;
  static const double barGap = 6;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final strength = PasswordRules.strength(password);
    final filled = strength == PasswordStrength.none
        ? 0
        : PasswordRules.score(password).clamp(1, 4);
    final (
      Color color,
      IconData icon,
      String label,
      String tip,
      bool fill,
    ) = switch (strength) {
      PasswordStrength.none => (
        colors.surfaceHigh,
        Symbols.info,
        '',
        '',
        false,
      ),
      PasswordStrength.weak => (
        colors.error,
        Symbols.report,
        t.passwordStrengthWeak,
        t.passwordStrengthWeakTip,
        false,
      ),
      PasswordStrength.medium => (
        colors.warning,
        Symbols.info,
        t.passwordStrengthMedium,
        t.passwordStrengthMediumTip,
        false,
      ),
      PasswordStrength.strong => (
        colors.secondary,
        Symbols.check_circle,
        t.passwordStrengthStrong,
        t.passwordStrengthStrongTip,
        true,
      ),
    };
    // `warning` text on white is too faint; the medium label uses
    // `warningText` (the bars keep `warning`).
    final textColor = strength == PasswordStrength.medium
        ? colors.warningText
        : color;

    return Semantics(
      label: strength == PasswordStrength.none
          ? null
          : t.passwordStrengthLabel(label),
      liveRegion: true,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: barGap),
                Expanded(
                  child: AnimatedContainer(
                    key: ValueKey('passwordStrengthBar$i'),
                    duration: const Duration(milliseconds: 300),
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: i < filled ? color : colors.surfaceHigh,
                      borderRadius: BorderRadius.circular(barHeight / 2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (strength != PasswordStrength.none) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(icon, size: 15, color: textColor, fill: fill ? 1 : 0),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: AppTextStyles.labelMd.copyWith(color: textColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tip,
                    textAlign: TextAlign.end,
                    style: AppTextStyles.labelSm.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
