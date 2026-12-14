// The confirm dialog (PLAN §3: cancel order, delete card, delete account,
// logout), styled like the Stitch 11.4 modal: white, radius 12, padding 24,
// centred, an optional tinted icon circle, and full-width actions.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'app_bottom_sheet.dart';
import 'app_button.dart';

/// Asks the user to confirm. Returns `true` only when they tap confirm;
/// cancel, the scrim and back all return `false`.
///
/// Set [destructive] for logout and deletes: a red confirm button and a red
/// icon circle.
Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String confirmLabel,
  String? message,
  String? cancelLabel,
  IconData? icon,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: appScrimColor(context),
    builder: (context) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      icon: icon,
      destructive: destructive,
    ),
  );
  return result ?? false;
}

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.message,
    this.cancelLabel,
    this.icon,
    this.destructive = false,
  });

  final String title;
  final String? message;
  final String confirmLabel;

  /// Defaults to "إلغاء" / "Cancel".
  final String? cancelLabel;
  final IconData? icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rLg,
            boxShadow: AppShadows.of(context).l3,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (icon != null) ...[
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: destructive
                            ? colors.errorContainer
                            : colors.selectedTint,
                      ),
                      child: Icon(
                        icon,
                        size: 32,
                        color: destructive ? colors.error : colors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineMd.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textBody,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  variant: destructive
                      ? AppButtonVariant.danger
                      : AppButtonVariant.primary,
                  label: confirmLabel,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton.text(
                  label: cancelLabel ?? t.actionCancel,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
