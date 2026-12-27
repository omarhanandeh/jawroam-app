// Sign up (10.1), from Stitch `ccdebacb` "أنشئ حسابك": a frosted top bar
// with back and the EN/ع pill, the logo, "أنشئ حسابك" and its subtitle, then
// a white card with name, email (optional), phone (with the WhatsApp helper), password,
// confirm, the terms checkbox, the "إنشاء حساب" button and the login link.
//
// The frame's country chevron on the phone is left out (PLAN §0 #13). A
// live match hint sits under the confirm field (as on 10.3).
//
// "إنشاء حساب" is disabled only while its request is in flight. A tap with
// a field missing or wrong, or the terms unticked, shows what's wrong under
// each one and scrolls to the first.
//
// Nothing is created here: `POST /auth/register` only checks the form
// (API.md §4.1). A phone that already has an account (`phone_taken`) says so
// under its field, with a "Log in" button that takes the number along. On success the form is kept in memory as a [SignUpDraft]
// and [RegisterPage.onChecked] is called (T-2.8 opens the OTP sheet).

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/phone.dart';
import '../../../core/utils/reveal.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/match_hint.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/registration.dart';
import 'register_controller.dart';
import 'widgets/auth_widgets.dart';

/// What the form does once [SignUpChecked] is done.
enum SignUpReturn {
  /// "Edit" on the OTP sheet: focus the phone field, its text selected.
  editPhone,
}

/// Called once the server accepted the form; the draft is already kept in
/// [registrationDraftProvider]. It may answer with a [SignUpReturn].
typedef SignUpChecked = FutureOr<SignUpReturn?> Function(
  BuildContext context,
  SignUpDraft draft,
);

/// What sign-up pops with for login, passed on by forgot password when it's
/// between the two.
class BackToLogin {
  const BackToLogin([this.phone]);

  /// E.164: fills in login's phone field.
  final String? phone;
}

/// The sign-up route, `/auth/register?from=`.
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key, this.from, this.phone, this.onChecked});

  /// Builds the page from the route's query, and the [phone] passed with it.
  factory RegisterPage.fromUri(
    Uri uri, {
    String? phone,
    SignUpChecked? onChecked,
  }) => RegisterPage(
    from: AppRoutes.safeFrom(uri.queryParameters['from']),
    phone: phone,
    onChecked: onChecked,
  );

  /// Where to return once signed in; passed on to login and 10.1.2.
  final String? from;

  /// Fills in the phone field (E.164): "Create account" on login and forgot
  /// password, when the number has no account.
  final String? phone;

  final SignUpChecked? onChecked;

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  late final Map<RegisterField, TextEditingController> _text = {
    for (final field in _textFields) field: TextEditingController(),
  };
  late final Map<RegisterField, FocusNode> _focus = {
    for (final field in _textFields) field: FocusNode(),
  };
  final Map<RegisterField, GlobalKey> _keys = {
    for (final field in RegisterField.values) field: GlobalKey(),
  };
  final Map<RegisterField, String> _last = {};
  bool _acceptTerms = false;

  /// Set by a tap on the button with the form not ready. From then on each
  /// field shows what's wrong with it, and loses the line once it's right.
  bool _showProblems = false;

  static const _textFields = [
    RegisterField.name,
    RegisterField.email,
    RegisterField.phone,
    RegisterField.password,
    RegisterField.confirmation,
  ];

  TextEditingController _c(RegisterField field) => _text[field]!;

  @override
  void initState() {
    super.initState();
    _c(RegisterField.phone).text = JordanPhone.format(widget.phone ?? '');
    // Back from 10.1.2 with a field error, the form is still filled in.
    // Refill it from the draft too, should this page be built again.
    final kept = ref.read(registrationDraftProvider)?.draft;
    if (kept != null) {
      _c(RegisterField.name).text = kept.name;
      _c(RegisterField.email).text = kept.email ?? '';
      _c(RegisterField.phone).text = JordanPhone.format(kept.phone);
      _c(RegisterField.password).text = kept.password;
      _c(RegisterField.confirmation).text = kept.password;
      _acceptTerms = kept.acceptTerms;
    }
    for (final MapEntry(key: field, value: controller) in _text.entries) {
      _last[field] = controller.text;
      controller.addListener(() => _changed(field));
    }
    _focus[RegisterField.email]!.addListener(_emailFocusChanged);
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Rebuilds for the hints and clears the field's error once it changes.
  void _changed(RegisterField field) {
    final text = _c(field).text;
    if (_last[field] == text) return;
    _last[field] = text;
    final controller = ref.read(registerControllerProvider.notifier);
    controller.clearField(field);
    // The server checks the confirmation against the password.
    if (field == RegisterField.password) {
      controller.clearField(RegisterField.confirmation);
    }
    setState(() {});
  }

  /// The email format error waits until the user leaves the field.
  bool _emailTouched = false;

  void _emailFocusChanged() {
    if (!_focus[RegisterField.email]!.hasFocus &&
        _c(RegisterField.email).text.trim().isNotEmpty &&
        !_emailTouched) {
      setState(() => _emailTouched = true);
    }
  }

  String get _password => _c(RegisterField.password).text;
  String get _confirmation => _c(RegisterField.confirmation).text;

  /// What stops [field] from being sent, in words for the user; `null`
  /// when it's fine. The checks match the server's rules (API.md §4.1).
  String? _problem(AppLocalizations t, RegisterField field) {
    switch (field) {
      case RegisterField.name:
        final length = _c(field).text.trim().characters.length;
        if (length == 0) return t.registerNameRequired;
        if (length < RegisterRules.nameMin) return t.registerNameTooShort;
        if (length > RegisterRules.nameMax) return t.registerNameTooLong;
      case RegisterField.email:
        // Optional: only a typed email is checked.
        if (_c(field).text.trim().isNotEmpty &&
            !RegisterRules.isValidEmail(_c(field).text)) {
          return t.registerEmailInvalid;
        }
      case RegisterField.phone:
        if (_c(field).text.trim().isEmpty) return t.phoneRequired;
        if (!JordanPhone.isValid(_c(field).text)) return t.phoneInvalid;
      case RegisterField.password:
        if (_password.isEmpty) return t.passwordRequired;
        if (!PasswordRules.isValid(_password)) return t.passwordTooWeak;
      case RegisterField.confirmation:
        if (_confirmation.isEmpty) return t.passwordConfirmRequired;
        if (!MatchHint.matches(_password, _confirmation)) {
          return t.passwordsDontMatch;
        }
      case RegisterField.acceptTerms:
        if (!_acceptTerms) return t.registerTermsRequired;
    }
    return null;
  }

  Future<void> _submit() async {
    if (ref.read(registerControllerProvider).submitting) return;
    final t = AppLocalizations.of(context)!;
    final phone = JordanPhone.toE164(_c(RegisterField.phone).text);
    final firstProblem = RegisterField.values
        .where((field) => _problem(t, field) != null)
        .firstOrNull;
    if (firstProblem != null || phone == null) {
      setState(() => _showProblems = true);
      revealProblem(_keys[firstProblem ?? RegisterField.phone]!);
      return;
    }
    FocusScope.of(context).unfocus();
    final email = _c(RegisterField.email).text.trim();
    final draft = RegistrationDraft(
      name: _c(RegisterField.name).text.trim(),
      email: email.isEmpty ? null : email,
      phone: phone,
      password: _password,
      acceptTerms: _acceptTerms,
    );
    final kept = await ref
        .read(registerControllerProvider.notifier)
        .submit(draft);
    if (!mounted) return;
    if (kept != null) {
      final back = await widget.onChecked?.call(context, kept);
      if (!mounted) return;
      if (back == SignUpReturn.editPhone) _focusPhone();
    }
    // Refused here, by the OTP sheet or by 10.1.2: the button is at the
    // bottom of the form, so the phone may be off screen.
    if (_phoneTaken(ref.read(registerControllerProvider))) {
      revealProblem(_keys[RegisterField.phone]!);
    }
  }

  static bool _phoneTaken(RegisterState state) =>
      state.errorFor(RegisterField.phone)?.taken ?? false;

  /// Focuses the phone field with its text selected, ready to retype.
  void _focusPhone() {
    final phone = _c(RegisterField.phone);
    _focus[RegisterField.phone]!.requestFocus();
    phone.selection = TextSelection(
      baseOffset: 0,
      extentOffset: phone.text.length,
    );
  }

  /// Back to login, with [phone] filled in: pop when login is under this
  /// page, otherwise open it.
  void _toLogin({String? phone}) {
    if (context.canPop()) {
      context.pop(BackToLogin(phone));
    } else {
      context.go(AppRoutes.loginLocation(from: widget.from), extra: phone);
    }
  }

  void _toggleTerms() {
    setState(() => _acceptTerms = !_acceptTerms);
    ref
        .read(registerControllerProvider.notifier)
        .clearField(RegisterField.acceptTerms);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final state = ref.watch(registerControllerProvider);
    // Keeps the draft alive while the page is open (it's auto-disposed).
    ref.watch(registrationDraftProvider);

    // The server's error for the field, or else what a refused tap found.
    String? errorOf(RegisterField field, {String? taken}) {
      final error = state.errorFor(field);
      if (error == null) return _showProblems ? _problem(t, field) : null;
      return error.taken ? taken : error.message;
    }

    final confirmationError = errorOf(RegisterField.confirmation);
    final emailFormatError =
        _emailTouched &&
            _c(RegisterField.email).text.trim().isNotEmpty &&
            !RegisterRules.isValidEmail(_c(RegisterField.email).text)
        ? t.registerEmailInvalid
        : null;
    final passwordRuleHint =
        _password.isNotEmpty && !PasswordRules.isValid(_password)
        ? t.passwordRuleLengthNumber
        : null;

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        frosted: true,
        showBack: true,
        actions: const [LanguagePill()],
      ),
      // With extendBodyBehindAppBar, SafeArea already leaves room for the
      // bar, so the content starts 4px under it, as in the frame.
      body: SafeArea(
        child: AutofillGroup(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.xs,
              AppSpacing.screenMargin,
              32,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthLogo(),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      t.registerTitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineLg.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.registerSubtitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AuthCard(
                      children: [
                        if (state.failure case final failure?)
                          AuthNotice.error(_failureText(t, failure)),
                        AppTextField(
                          key: _keys[RegisterField.name],
                          controller: _c(RegisterField.name),
                          focusNode: _focus[RegisterField.name],
                          label: t.registerNameLabel,
                          hint: t.registerNameHint,
                          errorText: errorOf(RegisterField.name),
                          keyboardType: TextInputType.name,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          onSubmitted: (_) =>
                              _focus[RegisterField.email]!.requestFocus(),
                        ),
                        AppTextField(
                          key: _keys[RegisterField.email],
                          controller: _c(RegisterField.email),
                          focusNode: _focus[RegisterField.email],
                          label: t.registerEmailLabel,
                          optional: true,
                          hint: t.registerEmailHint,
                          errorText:
                              errorOf(
                                RegisterField.email,
                                taken: t.registerEmailTaken,
                              ) ??
                              emailFormatError,
                          ltr: true,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          onSubmitted: (_) =>
                              _focus[RegisterField.phone]!.requestFocus(),
                        ),
                        Column(
                          key: _keys[RegisterField.phone],
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PhoneField(
                              controller: _c(RegisterField.phone),
                              focusNode: _focus[RegisterField.phone],
                              label: t.phoneLabel,
                              helperText: t.registerPhoneHelper,
                              helperLeading: Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: WhatsAppLogo(
                                  size: 16,
                                  color: colors.whatsapp,
                                ),
                              ),
                              errorText: errorOf(
                                RegisterField.phone,
                                taken: t.registerPhoneTaken,
                              ),
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) =>
                                  _focus[RegisterField.password]!
                                      .requestFocus(),
                            ),
                            if (_phoneTaken(state)) ...[
                              const SizedBox(height: AppSpacing.xs),
                              AppButton.secondaryCompact(
                                label: t.registerPhoneTakenLogin,
                                expand: true,
                                onPressed: () => _toLogin(
                                  phone: JordanPhone.toE164(
                                    _c(RegisterField.phone).text,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        PasswordField(
                          key: _keys[RegisterField.password],
                          controller: _c(RegisterField.password),
                          focusNode: _focus[RegisterField.password],
                          label: t.passwordLabel,
                          newPassword: true,
                          helperText: passwordRuleHint,
                          errorText: errorOf(RegisterField.password),
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) =>
                              _focus[RegisterField.confirmation]!
                                  .requestFocus(),
                        ),
                        Column(
                          key: _keys[RegisterField.confirmation],
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PasswordField(
                              controller: _c(RegisterField.confirmation),
                              focusNode: _focus[RegisterField.confirmation],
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
                                password: _password,
                                confirmation: _confirmation,
                              ),
                          ],
                        ),
                        _TermsCheckbox(
                          key: _keys[RegisterField.acceptTerms],
                          value: _acceptTerms,
                          onToggle: _toggleTerms,
                          error: errorOf(RegisterField.acceptTerms),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: AppButton.primary(
                            label: t.registerSubmit,
                            trailingIcon: Symbols.arrow_forward,
                            mirrorIconsInRtl: true,
                            expand: true,
                            loading: state.submitting,
                            onPressed: _submit,
                          ),
                        ),
                        _LoginLine(onTap: _toLogin),
                      ],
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

  String _failureText(AppLocalizations t, ApiException e) =>
      e.errorCode == ApiErrorCode.networkError
      ? t.errorOfflineMessage
      : e.message ?? t.errorGenericMessage;
}

/// "بوافق على الشروط والأحكام و سياسة الخصوصية": a 20px checkbox, and a
/// 12/600 muted label with bold underlined `secondary` links. Tapping the
/// label (outside the links) toggles the box.
class _TermsCheckbox extends StatefulWidget {
  const _TermsCheckbox({
    super.key,
    required this.value,
    required this.onToggle,
    this.error,
  });

  final bool value;
  final VoidCallback onToggle;
  final String? error;

  @override
  State<_TermsCheckbox> createState() => _TermsCheckboxState();
}

class _TermsCheckboxState extends State<_TermsCheckbox> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => context.push(AppRoutes.legal('terms'));
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () => context.push(AppRoutes.legal('privacy'));

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final base = AppTextStyles.labelMd.copyWith(color: colors.textMuted);
    final link = base.copyWith(
      color: colors.secondary,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: colors.secondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: widget.onToggle,
          // The labelled checkbox and the two links are the controls for
          // screen readers; the row is a bigger tap area for fingers.
          excludeFromSemantics: true,
          borderRadius: AppRadius.rMd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Row(
              children: [
                Semantics(
                  label: t.registerAcceptTermsLabel,
                  child: SizedBox.square(
                    dimension: 20,
                    child: Checkbox(
                      value: widget.value,
                      onChanged: (_) => widget.onToggle(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      isError: widget.error != null,
                      // The theme's own side would win over `isError`.
                      side: widget.error != null
                          ? BorderSide(color: colors.error, width: 1.5)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: base,
                      children: [
                        TextSpan(text: t.registerTermsPrefix),
                        TextSpan(
                          text: t.registerTermsLink,
                          style: link,
                          recognizer: _terms,
                        ),
                        TextSpan(text: t.registerTermsAnd),
                        TextSpan(
                          text: t.legalPrivacy,
                          style: link,
                          recognizer: _privacy,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: AppTextStyles.labelMd.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

/// "عندك حساب؟ سجّل دخولك".
class _LoginLine extends StatelessWidget {
  const _LoginLine({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          t.registerHaveAccount,
          style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
        ),
        AuthLink(label: t.registerLoginLink, onTap: onTap),
      ],
    );
  }
}
