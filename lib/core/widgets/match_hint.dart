// The line under a confirm-password field (PLAN §3), from Stitch 10.3: a
// check and "match" in green, or a cross and "don't match" in red.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Whether [confirmation] matches [password], live. Shows nothing until
/// something is typed in the confirm field.
class MatchHint extends StatelessWidget {
  const MatchHint({
    super.key,
    required this.password,
    required this.confirmation,
  });

  final String password;
  final String confirmation;

  /// Whether the hint says the passwords match.
  static bool matches(String password, String confirmation) =>
      confirmation.isNotEmpty && password == confirmation;

  @override
  Widget build(BuildContext context) {
    if (confirmation.isEmpty) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final ok = matches(password, confirmation);
    // `successText` rather than the frame's `success`: 10px light green on
    // white is too faint to read.
    final color = ok ? colors.successText : colors.error;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 6, start: 4),
        child: Row(
          children: [
            Icon(
              ok ? Symbols.check : Symbols.close,
              size: 14,
              color: ok ? colors.success : colors.error,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                ok ? t.passwordsMatch : t.passwordsDontMatch,
                style: AppTextStyles.labelSm.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
