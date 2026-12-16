// Password rule chips (PLAN §3), from Stitch 10.3: a muted box with the
// caption "شروط كلمة المرور:" and one pill per rule, green once it's met.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'password_field.dart';

/// One rule as a pill: `check_circle` on `successSurface` in `secondary`
/// when [met], an empty circle on `surfaceContainer` in `textMuted` when not.
class RuleChip extends StatelessWidget {
  const RuleChip({super.key, required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = met ? colors.secondary : colors.textMuted;
    return Semantics(
      checked: met,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: met ? colors.successSurface : colors.surfaceContainer,
          borderRadius: AppRadius.rFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              met ? Symbols.check_circle : Symbols.radio_button_unchecked,
              size: 14,
              color: color,
              fill: met ? 1 : 0,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.labelSm.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The rules box of 10.3 for [password]: the caption and the app's one rule
/// (at least 8 characters including a number, [PasswordRules.isValid]).
class PasswordRulesBox extends StatelessWidget {
  const PasswordRulesBox({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceLow.withValues(alpha: 0.7),
        borderRadius: AppRadius.rLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.passwordRulesTitle,
            style: AppTextStyles.labelSm.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              RuleChip(
                label: t.passwordRuleLengthNumber,
                met: PasswordRules.isValid(password),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
