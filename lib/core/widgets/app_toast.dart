// A short confirmation, such as "copied" or "saved" (PLAN §3): a navy pill
// snackbar floating above the bottom of the screen.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

abstract final class AppToast {
  /// How long a toast stays when no duration is given.
  static const Duration defaultDuration = Duration(seconds: 2);

  /// Shows [message] (already translated), replacing any toast on screen.
  /// Does nothing when there's no `ScaffoldMessenger` above [context].
  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    Duration duration = defaultDuration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final colors = AppColors.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          behavior: SnackBarBehavior.floating,
          backgroundColor: colors.navyDark,
          elevation: 0,
          shape: const StadiumBorder(),
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            0,
            AppSpacing.screenMargin,
            AppSpacing.md,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: colors.secondaryFixed),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  message,
                  style: AppTextStyles.labelLg.copyWith(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
  }
}
