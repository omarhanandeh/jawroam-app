// Login (10), from Stitch `ba2b64c6` "تسجيل الدخول - الحالة الافتراضية":
// a frosted top bar with back and the EN/ع pill, two soft glows, the logo,
// "أهلاً فيك من جديد" and its subtitle, then a white card with the phone and
// password fields, "نسيت كلمة السر؟", the login button and the sign-up
// link, and the Terms / Privacy line under the card.
//
// The frame's "تذكرني" (remember me) is left out: tokens don't expire, so
// the user always stays signed in until logout (TASKS T-2.5). Its country
// chevron is left out too (PLAN §0 #13).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/phone.dart';
import '../../../core/utils/reveal.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import 'login_controller.dart';
import 'register_page.dart';
import 'widgets/auth_widgets.dart';

/// The login route, `/auth/login?from=&reason=`.
///
/// [from] is where to return after signing in: the router sends a signed-in
/// user from `/auth/*` to it (or the Store). [reason] is set when the server
/// ended the session (`sessionExpired` or `suspended`), and shows why.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.from, this.reason, this.phone});

  /// Builds the page from the route's query, and the [phone] passed with it.
  factory LoginPage.fromUri(Uri uri, {String? phone}) => LoginPage(
    phone: phone,
    from: AppRoutes.safeFrom(uri.queryParameters['from']),
    reason: switch (uri.queryParameters['reason']) {
      'sessionExpired' => SignedOutReason.sessionExpired,
      'suspended' => SignedOutReason.suspended,
      _ => null,
    },
  );

  final String? from;
  final SignedOutReason? reason;

  /// Fills in the phone field (E.164): sign-up's "Log in" button, when the
  /// number already has an account.
  final String? phone;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _phone.text = JordanPhone.format(widget.phone ?? '');
    _phone.addListener(_changed);
    _password.addListener(_changed);
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String? _lastPhone;
  String? _lastPassword;

  /// Rebuilds for the field errors and clears the last error once a field
  /// changes.
  void _changed() {
    if (_phone.text == _lastPhone && _password.text == _lastPassword) return;
    _lastPhone = _phone.text;
    _lastPassword = _password.text;
    ref.read(loginControllerProvider.notifier).clearError();
    setState(() {});
  }

  final _phoneKey = GlobalKey();
  final _passwordKey = GlobalKey();

  /// Set by a tap on the button with a field missing or wrong. From then
  /// on each field shows what's wrong with it, until it's right.
  bool _showProblems = false;

  String? _phoneProblem(AppLocalizations t) => _phone.text.trim().isEmpty
      ? t.phoneRequired
      : (JordanPhone.isValid(_phone.text) ? null : t.phoneInvalid);

  String? _passwordProblem(AppLocalizations t) =>
      _password.text.isEmpty ? t.passwordRequired : null;

  /// "تسجيل الدخول" is disabled only while its request is in flight. A tap
  /// with a field missing or wrong shows what's wrong under it and scrolls
  /// to the first.
  Future<void> _submit() async {
    if (ref.read(loginControllerProvider).submitting) return;
    final t = AppLocalizations.of(context)!;
    final phone = JordanPhone.toE164(_phone.text);
    final phoneWrong = phone == null || _phoneProblem(t) != null;
    if (phoneWrong || _passwordProblem(t) != null) {
      setState(() => _showProblems = true);
      revealProblem(phoneWrong ? _phoneKey : _passwordKey);
      return;
    }
    FocusScope.of(context).unfocus();
    await ref
        .read(loginControllerProvider.notifier)
        .submit(phone: phone, password: _password.text);
  }

  /// Back: pop when there's a page under login; otherwise go to `from` if a
  /// guest may see it, or the Store.
  void _back() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final from = widget.from;
    final path = from == null ? null : Uri.tryParse(from)?.path;
    context.go(
      from != null && path != null && !AppRoutes.needsAuth(path)
          ? from
          : AppRoutes.store,
    );
  }

  /// Opens sign-up or forgot password over login, with sign-up's [phone]
  /// filled in. Sign-up's "Log in" button comes back with its phone.
  Future<void> _open(String path, {String? phone}) async {
    final back = await context.push<BackToLogin>(
      Uri(path: path, queryParameters: {'from': ?widget.from}).toString(),
      extra: phone,
    );
    if (!mounted || back?.phone == null) return;
    // Also when the number is the one already typed.
    ref.read(loginControllerProvider.notifier).clearError();
    _phone.text = JordanPhone.format(back!.phone!);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final state = ref.watch(loginControllerProvider);
    final error = state.error;
    final apiError = error is LoginFailed ? error.exception : null;

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        frosted: true,
        showBack: true,
        onBack: _back,
        actions: const [LanguagePill()],
      ),
      body: Stack(
        children: [
          const AuthGlows(),
          // With extendBodyBehindAppBar, SafeArea already leaves room for
          // the bar, so the logo starts 20px under it, as in the frame.
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.lg,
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
                      const SizedBox(height: 12),
                      Text(
                        t.loginTitle,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.headlineLg.copyWith(
                          fontSize: 24,
                          height: 1.25,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.loginSubtitle,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      AuthCard(
                        children: [
                          ..._notices(context, error),
                          PhoneField(
                            key: _phoneKey,
                            controller: _phone,
                            label: t.phoneLabel,
                            errorText: _showProblems ? _phoneProblem(t) : null,
                            apiError: apiError,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => _passwordFocus.requestFocus(),
                          ),
                          PasswordField(
                            key: _passwordKey,
                            controller: _password,
                            focusNode: _passwordFocus,
                            label: t.passwordLabel,
                            hint: t.passwordLabel,
                            apiError: apiError,
                            errorText: error is LoginInvalidCredentials
                                ? t.loginInvalidCredentials
                                : (_showProblems ? _passwordProblem(t) : null),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: AuthLink(
                              label: t.loginForgotPassword,
                              onTap: () => _open(AppRoutes.authForgot),
                            ),
                          ),
                          AppButton.primary(
                            label: t.actionLogin,
                            trailingIcon: Symbols.arrow_forward,
                            mirrorIconsInRtl: true,
                            expand: true,
                            loading: state.submitting,
                            onPressed: _submit,
                          ),
                          _SignUpLine(
                            onTap: () => _open(AppRoutes.authRegister),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const _LegalLine(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The notices at the top of the card: why the session ended (from the
  /// route), or why the last attempt failed.
  List<Widget> _notices(BuildContext context, LoginError? error) {
    final t = AppLocalizations.of(context)!;
    final session = ref.watch(sessionProvider);
    switch (error) {
      case LoginSuspended(:final message):
        return [_suspended(message ?? t.loginSuspendedFallback)];
      case LoginAccountNotFound(:final message):
        return [
          AuthNotice.error(
            message ?? t.accountNotFoundFallback,
            actionLabel: t.accountNotFoundCreate,
            onAction: () => _open(
              AppRoutes.authRegister,
              phone: JordanPhone.toE164(_phone.text),
            ),
          ),
        ];
      case LoginLocked(:final minutes):
        return [AuthNotice.warning(t.loginLocked(minutes))];
      case LoginFailed(:final exception)
          when exception.errorCode != ApiErrorCode.validationFailed:
        return [
          AuthNotice.error(
            exception.errorCode == ApiErrorCode.networkError
                ? t.errorOfflineMessage
                : exception.message ?? t.errorGenericMessage,
          ),
        ];
      case LoginInvalidCredentials() || LoginFailed() || null:
        break;
    }
    if (error != null) return const [];
    return switch (widget.reason) {
      SignedOutReason.suspended => [
        _suspended(
          (session is SessionGuest ? session.message : null) ??
              t.loginSuspendedFallback,
        ),
      ],
      SignedOutReason.sessionExpired => [
        AuthNotice.info(t.sessionExpiredMessage),
      ],
      null => const [],
    };
  }

  Widget _suspended(String message) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AuthNotice.error(message),
      const SizedBox(height: 8),
      WhatsAppSupportCard.compact(
        title: AppLocalizations.of(context)!.whatsappCardTitle,
      ),
    ],
  );
}

/// "ما عندك حساب؟ أنشئ حساب جديد".
class _SignUpLine extends StatelessWidget {
  const _SignUpLine({required this.onTap});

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
          t.loginNoAccount,
          style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
        ),
        AuthLink(label: t.loginCreateAccount, onTap: onTap),
      ],
    );
  }
}

/// "بتسجيلك بتوافق على الشروط و سياسة الخصوصية", 10px muted with
/// `secondary` links to `/legal/terms` and `/legal/privacy`.
class _LegalLine extends StatefulWidget {
  const _LegalLine();

  @override
  State<_LegalLine> createState() => _LegalLineState();
}

class _LegalLineState extends State<_LegalLine> {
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
    final base = AppTextStyles.labelSm.copyWith(color: colors.textMuted);
    final link = base.copyWith(
      color: colors.secondary,
      fontWeight: FontWeight.w600,
    );
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: t.loginTermsPrefix),
          TextSpan(text: t.legalTerms, style: link, recognizer: _terms),
          TextSpan(text: t.loginTermsAnd),
          TextSpan(text: t.legalPrivacy, style: link, recognizer: _privacy),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
