// Change password (11.4): `PUT /profile/password` (API.md §5.2).
//
// Stitch `4c6ffaf1`: a back top bar "تغيير كلمة المرور"; the current
// password with "نسيت كلمة المرور؟" (10.2) on its label row; the new
// password with the 4-bar strength meter and the rules box; the
// confirmation with its live match line; and a sticky "حفظ كلمة المرور".
// Success shows a dialog with a green check and "رجوع للحساب".
//
// The current token stays valid (other devices are signed out), so the
// user stays signed in. The link color is `secondary` (PLAN §0 #5), not the
// frame's `#00A6B4`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/match_hint.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/password_strength_meter.dart';
import '../../../core/widgets/rule_chip.dart';
import '../../../core/widgets/sticky_cta_bar.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/widgets/auth_widgets.dart'
    show AuthLink, AuthNotice;
import 'change_password_controller.dart';

class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmationFocus = FocusNode();

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirmation.dispose();
    _passwordFocus.dispose();
    _confirmationFocus.dispose();
    super.dispose();
  }

  void _changed() {
    ref.read(changePasswordControllerProvider.notifier).clearError();
    setState(() {});
  }

  bool get _canSubmit =>
      _current.text.isNotEmpty &&
      PasswordRules.isValid(_password.text) &&
      MatchHint.matches(_password.text, _confirmation.text);

  void _submit() {
    if (!_canSubmit) return;
    FocusScope.of(context).unfocus();
    ref
        .read(changePasswordControllerProvider.notifier)
        .submit(currentPassword: _current.text, password: _password.text);
  }

  Future<void> _showDone() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: appScrimColor(context),
      builder: (_) => const PasswordChangedDialog(),
    );
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.account);
    }
  }

  void _forgot() => context.push(
    Uri(
      path: AppRoutes.authForgot,
      queryParameters: {'from': AppRoutes.account},
    ).toString(),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final state = ref.watch(changePasswordControllerProvider);
    ref.listen(changePasswordControllerProvider, (previous, next) {
      if (previous?.done != true && next.done) _showDone();
    });
    final error = state.error;
    final fields = error is ChangeFieldErrors ? error : null;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppTopBar(title: t.profileMenuChangePassword, showBack: true),
      bottomNavigationBar: StickyCtaBar(
        cta: AppButton.primary(
          label: t.resetSave,
          loading: state.saving,
          loadingLabel: t.editAccountSaving,
          expand: true,
          onPressed: _canSubmit && !state.done && error is! ChangeLocked
              ? _submit
              : null,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: AutofillGroup(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.md,
              AppSpacing.screenMargin,
              AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_notice(t, error) case final notice?) ...[
                      notice,
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    PasswordField(
                      controller: _current,
                      label: t.changePasswordCurrentLabel,
                      labelTrailing: AuthLink(
                        label: t.loginForgotPassword,
                        onTap: _forgot,
                      ),
                      enabled: !state.saving,
                      errorText: error is ChangeWrongPassword
                          ? (error.message ?? t.changePasswordWrongCurrent)
                          : null,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _changed(),
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    PasswordField(
                      controller: _password,
                      focusNode: _passwordFocus,
                      label: t.resetPasswordLabel,
                      newPassword: true,
                      enabled: !state.saving,
                      errorText: error is ChangeUnchanged
                          ? t.changePasswordUnchanged
                          : fields?.password,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _changed(),
                      onSubmitted: (_) => _confirmationFocus.requestFocus(),
                    ),
                    const SizedBox(height: 12),
                    PasswordStrengthMeter(password: _password.text),
                    const SizedBox(height: AppSpacing.sm),
                    PasswordRulesBox(password: _password.text),
                    const SizedBox(height: AppSpacing.lg),
                    PasswordField(
                      controller: _confirmation,
                      focusNode: _confirmationFocus,
                      label: t.registerConfirmLabel,
                      hint: t.registerConfirmHint,
                      newPassword: true,
                      enabled: !state.saving,
                      errorText: fields?.confirmation,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _changed(),
                      onSubmitted: (_) => _submit(),
                    ),
                    MatchHint(
                      password: _password.text,
                      confirmation: _confirmation.text,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _notice(AppLocalizations t, ChangePasswordError? error) =>
      switch (error) {
        ChangeLocked(:final minutes) => AuthNotice.warning(
          t.loginLocked(minutes),
        ),
        ChangeFailed(:final offline, :final message) => AuthNotice.error(
          offline ? t.errorOfflineMessage : (message ?? t.changePasswordFailed),
        ),
        _ => null,
      };
}

/// The success dialog (Stitch 11.4): a 64px green circle with a check,
/// "تم التحديث بنجاح!", what changed, and "رجوع للحساب".
class PasswordChangedDialog extends StatelessWidget {
  const PasswordChangedDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rXl,
            boxShadow: AppShadows.of(context).l3,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: colors.successSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Symbols.check,
                    fill: 1,
                    size: 36,
                    color: colors.success,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  header: true,
                  child: Text(
                    t.changePasswordDoneTitle,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineMd.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.changePasswordDoneMessage,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMd.copyWith(color: colors.textBody),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton.primary(
                  label: t.changePasswordBackToAccount,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
