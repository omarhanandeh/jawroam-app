// New password (10.3), from Stitch `0103ed0e` "تعيين كلمة المرور الجديدة":
// a frosted top bar with back and the EN/ع pill, "كلمة سر جديدة" and its
// subtitle on the start side, then a white card with the new password and
// its 4-bar strength meter, the confirmation and its live match line, the
// rules box and "حفظ كلمة السر", and the WhatsApp help card under it.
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
import '../../../core/utils/reveal.dart';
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

  /// Rebuilds for the meter, the match line and the field errors, and
  /// clears the last error once a field changes.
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

  final _passwordKey = GlobalKey();
  final _confirmationKey = GlobalKey();

  /// Set by a tap on the button with a field missing or wrong. From then
  /// on each field shows what's wrong with it, until it's right.
  bool _showProblems = false;

  String? _passwordProblem(AppLocalizations t) => _password.text.isEmpty
      ? t.passwordNewRequired
      : (PasswordRules.isValid(_password.text) ? null : t.passwordTooWeak);

  String? _confirmationProblem(AppLocalizations t) => _confirmation.text.isEmpty
      ? t.passwordConfirmRequired
      : (MatchHint.matches(_password.text, _confirmation.text)
            ? null
            : t.passwordsDontMatch);

  /// "حفظ كلمة السر" is disabled only while its request is in flight. A
  /// tap with a field missing or wrong shows what's wrong under it and
  /// scrolls to the first.
  Future<void> _submit() async {
    if (ref.read(resetPasswordControllerProvider).submitting) return;
    final t = AppLocalizations.of(context)!;
    final passwordWrong = _passwordProblem(t) != null;
    if (passwordWrong || _confirmationProblem(t) != null) {
      setState(() => _showProblems = true);
      revealProblem(passwordWrong ? _passwordKey : _confirmationKey);
      return;
    }
    FocusScope.of(context).unfocus();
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
    final confirmationError =
        fieldError?.fieldError('password_confirmation') ??
        (_showProblems ? _confirmationProblem(t) : null);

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
                              key: _passwordKey,
                              controller: _password,
                              label: t.resetPasswordLabel,
                              newPassword: true,
                              autofocus: true,
                              errorText:
                                  fieldError?.fieldError('password') ??
                                  (_showProblems ? _passwordProblem(t) : null),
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
                            key: _confirmationKey,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              PasswordField(
                                controller: _confirmation,
                                focusNode: _confirmationFocus,
                                label: t.registerConfirmLabel,
                                hint: t.registerConfirmHint,
                                newPassword: true,
                                errorText: confirmationError,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(),
                              ),
                              // An error under the field says it already.
                              if (confirmationError == null)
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
                            onPressed: _submit,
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
