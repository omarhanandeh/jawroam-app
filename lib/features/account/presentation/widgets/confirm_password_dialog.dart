// Edit account (11.2): the current password, asked for before an email
// change (API.md §5.1). No separate design: the ConfirmDialog style
// (white, radius 12, padding 24) with a password field, like the
// delete-account dialog.
//
// The dialog sends the save itself. `wrong_password` shows on the field
// and `too_many_attempts` as a notice; it stays open for both. Any other
// result closes it: `true` when saved, `false` when the page should show
// the error (a taken email, a field error, a failure).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/password_field.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart' show AuthNotice;
import '../edit_account_controller.dart';

/// Asks for the password, then saves [name] (if it changed) and [email]
/// (blank removes it). [message] says what the password is for.
/// Returns whether the changes were saved.
Future<bool> showConfirmPasswordDialog(
  BuildContext context, {
  String? name,
  required String email,
  required String message,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierColor: appScrimColor(context),
    builder: (_) =>
        ConfirmPasswordDialog(name: name, email: email, message: message),
  );
  return saved ?? false;
}

class ConfirmPasswordDialog extends ConsumerStatefulWidget {
  const ConfirmPasswordDialog({
    super.key,
    this.name,
    required this.email,
    required this.message,
  });

  final String? name;
  final String email;
  final String message;

  @override
  ConsumerState<ConfirmPasswordDialog> createState() =>
      _ConfirmPasswordDialogState();
}

class _ConfirmPasswordDialogState extends ConsumerState<ConfirmPasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    ref
        .read(editAccountControllerProvider.notifier)
        .save(
          name: widget.name,
          email: widget.email,
          currentPassword: _password.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final state = ref.watch(editAccountControllerProvider);
    ref.listen(editAccountControllerProvider, (previous, next) {
      if (previous?.saving != true || next.saving) return;
      if (next.saved) {
        Navigator.of(context).pop(true);
      } else if (next.error != null && !next.passwordError) {
        Navigator.of(context).pop(false);
      }
    });
    final error = state.error;

    return PopScope(
      canPop: !state.saving,
      child: Dialog(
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      t.confirmPasswordTitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMd.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textBody,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PasswordField(
                    controller: _password,
                    label: t.deleteAccountPasswordLabel,
                    autofocus: true,
                    enabled: !state.saving,
                    errorText: error is EditWrongPassword
                        ? (error.message ?? t.deleteAccountWrongPassword)
                        : null,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      ref
                          .read(editAccountControllerProvider.notifier)
                          .clearError();
                      setState(() {});
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  if (error case EditLocked(:final minutes)) ...[
                    const SizedBox(height: AppSpacing.md),
                    AuthNotice.warning(t.loginLocked(minutes)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton.primary(
                    label: t.confirmPasswordAction,
                    loading: state.saving,
                    loadingLabel: t.editAccountSaving,
                    expand: true,
                    onPressed: _password.text.isEmpty || error is EditLocked
                        ? null
                        : _submit,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: t.actionCancel,
                    expand: true,
                    onPressed: state.saving
                        ? null
                        : () => Navigator.of(context).pop(false),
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
