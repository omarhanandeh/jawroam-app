// A blocking "please wait" over the whole app, for an action that takes a
// few seconds and must not be started twice (logging out).

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'app_bottom_sheet.dart' show appScrimColor;

/// Shows a spinner with [label] until [task] ends, then closes it and
/// returns the task's result. The dialog can't be dismissed, so the screen
/// under it can't be used meanwhile. An error from [task] is rethrown after
/// the dialog closes.
Future<T> runWithProgress<T>(
  BuildContext context, {
  required String label,
  required Future<T> Function() task,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: appScrimColor(context),
    builder: (_) => ProgressDialog(label: label),
  );
  navigator.push(route);
  try {
    return await task();
  } finally {
    if (route.isActive) navigator.removeRoute(route);
  }
}

class ProgressDialog extends StatelessWidget {
  const ProgressDialog({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PopScope(
      canPop: false,
      child: Center(
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Material(
            color: colors.surface,
            borderRadius: AppRadius.rLg,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      label,
                      style: AppTextStyles.labelLg.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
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
