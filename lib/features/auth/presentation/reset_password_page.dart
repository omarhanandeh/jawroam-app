// New password (10.3), from Stitch `0103ed0e` "تعيين كلمة المرور الجديدة":
// a frosted top bar with back and the EN/ع pill, "كلمة مرور جديدة" and its
// subtitle on the start side, then a white card with the new password and
// its 4-bar strength meter, the confirmation and its live match line, the
// rules box and "حفظ كلمة المرور", and the WhatsApp help card under it.
//
// The frame's success banner isn't used: the server answers with a token,
// so the user is signed in at once (PLAN 10.3) and the router leaves the
// auth screens for `from` (or the Store), with a "saved" toast. The button
// uses the app's 48px primary style (PLAN §0 #6).
//
// It opens only from 10.1.2 (`purpose=reset`), which keeps the reset token
// in memory ([passwordResetProvider]). Without it, or when the server
// refuses it (`invalid_reset_token`), the user goes back to 10.2 to ask for
// a new code.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/match_hint.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/password_strength_meter.dart';
import '../../../core/widgets/rule_chip.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import 'reset_password_controller.dart';
import 'verify_otp_controller.dart';
import 'widgets/auth_widgets.dart';

/// The new-password route, `/auth/reset-password?from=`.
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, this.from});

  /// Builds the page from the route's query.
  factory ResetPasswordPage.fromUri(Uri uri) =>
      ResetPasswordPage(from: AppRoutes.safeFrom(uri.queryParameters['from']));

  /// Where the router sends the user once signed in; kept when going back
  /// to 10.2.
  final String? from;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _confirmationFocus = FocusNode();
  String _lastPassword = '';
  String _lastConfirmation = '';

  @override
  void initState() {
    super.initState();
    _password.addListener(_changed);
    _confirmation.addListener(_changed);
    if (ref.read(passwordResetProvider) == null) {
      // After an app restart, or opened by link: there's no code to use.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _backToForgot(AppLocalizations.of(context)!.resetStartAgain);
      });
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    _confirmationFocus.dispose();
    super.dispose();
  }

  /// Rebuilds for the meter, the match line and the button, and clears the
  /// last error once a field changes.
  void _changed() {
    if (_password.text == _lastPassword &&
        _confirmation.text == _lastConfirmation) {
      return;
    }
    _lastPassword = _password.text;
    _lastConfirmation = _confirmation.text;
    ref.read(resetPasswordControllerProvider.notifier).clearError();
    setState(() {});
  }

  bool get _canSubmit =>
      PasswordRules.isValid(_password.text) &&
      MatchHint.matches(_password.text, _confirmation.text);

  Future<void> _submit() async {
    if (!_canSubmit) return;
    FocusScope.of(context).unfocus();
    final t = AppLocalizations.of(context)!;
    final outcome = await ref
        .read(resetPasswordControllerProvider.notifier)
        .submit(
          _password.text,
          onSaved: () {
            if (mounted) {
              AppToast.show(
                context,
                t.resetSaved,
                icon: Symbols.check_circle,
                duration: const Duration(seconds: 3),
              );
            }
          },
        );
    if (!mounted) return;
    switch (outcome) {
      case ResetTokenGone():
        _backToForgot(t.resetTokenGone);
      // A guest is now signed in, and the router leaves the auth screens on
      // its own. A user who was already signed in (from 11.4) stays here:
      // the reset flow is open to them, so the page goes on itself.
      case ResetSignedIn():
        context.go(widget.from ?? AppRoutes.store);
      case ResetNotDone():
        break;
    }
  }

  /// Back to 10.2 with [message]: pop when it's under this page (its phone
  /// is still filled in), otherwise open it.
  void _backToForgot(String message) {
    AppToast.show(
      context,
      message,
      icon: Symbols.info,
      duration: const Duration(seconds: 4),
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        Uri(
          path: AppRoutes.authForgot,
          queryParameters: widget.from == null ? null : {'from': widget.from},
        ).toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final state = ref.watch(resetPasswordControllerProvider);
    final failure = state.failure;
    final fieldError = failure?.errorCode == ApiErrorCode.validationFailed
        ? failure
        : null;
    final passwordFieldError =
        fieldError?.fieldError('password') ??
        fieldError?.fieldError('password_confirmation');

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        frosted: true,
        showBack: true,
        actions: const [LanguagePill()],
      ),
      // With extendBodyBehindAppBar, SafeArea already leaves room for the
      // bar, so the title starts 8px under it, as in the frame.
      body: SafeArea(
        child: AutofillGroup(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.sm,
              AppSpacing.screenMargin,
              32,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.resetTitle,
                      style: AppTextStyles.headlineXl.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.resetSubtitle,
                      style: AppTextStyles.bodyMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AuthCard(
                      children: [
                        if (failure != null && fieldError == null)
                          AuthNotice.error(
                            failure.errorCode == ApiErrorCode.networkError
                                ? t.errorOfflineMessage
                                : failure.message ?? t.errorGenericMessage,
                          ),
                        // A validation error on another field (phone,
                        // reset_token) has nowhere to go on this form.
                        if (fieldError != null && passwordFieldError == null)
                          AuthNotice.error(
                            fieldError.message ?? t.errorGenericMessage,
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PasswordField(
                              controller: _password,
                              label: t.resetPasswordLabel,
                              newPassword: true,
                              autofocus: true,
                              errorText: fieldError?.fieldError('password'),
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) =>
                                  _confirmationFocus.requestFocus(),
                            ),
                            const SizedBox(height: 12),
                            PasswordStrengthMeter(password: _password.text),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              PasswordField(
                                controller: _confirmation,
                                focusNode: _confirmationFocus,
                                label: t.registerConfirmLabel,
                                hint: t.registerConfirmHint,
                                newPassword: true,
                                errorText: fieldError?.fieldError(
                                  'password_confirmation',
                                ),
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) {
                                  if (_canSubmit) _submit();
                                },
                              ),
                              MatchHint(
                                password: _password.text,
                                confirmation: _confirmation.text,
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: PasswordRulesBox(password: _password.text),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: AppButton.primary(
                            label: t.resetSave,
                            trailingIcon: Symbols.arrow_forward,
                            mirrorIconsInRtl: true,
                            expand: true,
                            loading: state.submitting,
                            onPressed: _canSubmit ? _submit : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    const WhatsAppSupportCard.help(raised: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
