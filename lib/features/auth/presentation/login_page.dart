// Login (10), from Stitch `ba2b64c6` "تسجيل الدخول - الحالة الافتراضية":
// a frosted top bar with back and the EN/ع pill, two soft glows, the logo,
// "أهلاً فيك من جديد" and its subtitle, then a white card with the phone and
// password fields, "نسيت كلمة المرور؟", the login button and the sign-up
// link, and the Terms / Privacy line under the card.
//
// The frame's "تذكرني" (remember me) is left out: tokens don't expire, so
// the user always stays signed in until logout (TASKS T-2.5). Its country
// chevron is left out too (PLAN §0 #13).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import 'login_controller.dart';

/// The login route, `/auth/login?from=&reason=`.
///
/// [from] is where to return after signing in: the router sends a signed-in
/// user from `/auth/*` to it (or the Store). [reason] is set when the server
/// ended the session (`sessionExpired` or `suspended`), and shows why.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.from, this.reason});

  /// Builds the page from the route's query.
  factory LoginPage.fromUri(Uri uri) => LoginPage(
    from: AppRoutes.safeFrom(uri.queryParameters['from']),
    reason: switch (uri.queryParameters['reason']) {
      'sessionExpired' => SignedOutReason.sessionExpired,
      'suspended' => SignedOutReason.suspended,
      _ => null,
    },
  );

  final String? from;
  final SignedOutReason? reason;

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

  /// Rebuilds for the button and clears the last error once a field changes.
  void _changed() {
    if (_phone.text == _lastPhone && _password.text == _lastPassword) return;
    _lastPhone = _phone.text;
    _lastPassword = _password.text;
    ref.read(loginControllerProvider.notifier).clearError();
    setState(() {});
  }

  bool get _canSubmit =>
      JordanPhone.isValid(_phone.text) && _password.text.isNotEmpty;

  Future<void> _submit() async {
    final phone = JordanPhone.toE164(_phone.text);
    if (phone == null || _password.text.isEmpty) return;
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

  String _withFrom(String path) =>
      Uri(path: path, queryParameters: {'from': ?widget.from}).toString();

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
          const _Glows(),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.appBarHeight + 12,
                AppSpacing.screenMargin,
                32,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Logo(),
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
                      _Card(
                        children: [
                          ..._notices(context, error),
                          PhoneField(
                            controller: _phone,
                            label: t.phoneLabel,
                            apiError: apiError,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => _passwordFocus.requestFocus(),
                          ),
                          PasswordField(
                            controller: _password,
                            focusNode: _passwordFocus,
                            label: t.passwordLabel,
                            hint: t.passwordLabel,
                            apiError: apiError,
                            errorText: error is LoginInvalidCredentials
                                ? t.loginInvalidCredentials
                                : null,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              if (_canSubmit) _submit();
                            },
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: _Link(
                              label: t.loginForgotPassword,
                              onTap: () =>
                                  context.push(_withFrom(AppRoutes.authForgot)),
                            ),
                          ),
                          AppButton.primary(
                            label: t.actionLogin,
                            trailingIcon: Symbols.arrow_forward,
                            mirrorIconsInRtl: true,
                            expand: true,
                            loading: state.submitting,
                            onPressed: _canSubmit ? _submit : null,
                          ),
                          _SignUpLine(
                            onTap: () =>
                                context.push(_withFrom(AppRoutes.authRegister)),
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
      case LoginLocked(:final minutes):
        return [_Notice.warning(t.loginLocked(minutes))];
      case LoginFailed(:final exception)
          when exception.errorCode != ApiErrorCode.validationFailed:
        return [
          _Notice.error(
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
      SignedOutReason.sessionExpired => [_Notice.info(t.sessionExpiredMessage)],
      null => const [],
    };
  }

  Widget _suspended(String message) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Notice.error(message),
      const SizedBox(height: 8),
      WhatsAppSupportCard.compact(
        title: AppLocalizations.of(context)!.whatsappCardTitle,
      ),
    ],
  );
}

/// The white card: radius 12, 20px padding, a 1px border and a soft
/// shadow; its children 16px apart.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// The two blurred circles behind the header: `secondaryFixed` at 30 % on
/// the start side, and a pale blue at 40 % lower on the end side.
class _Glows extends StatelessWidget {
  const _Glows();

  static const Color _primaryFixed = Color(0xFFD5E3FF);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget glow(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
    return IgnorePointer(
      child: Stack(
        children: [
          PositionedDirectional(
            top: -40,
            start: -60,
            child: glow(300, colors.secondaryFixed.withValues(alpha: 0.3)),
          ),
          PositionedDirectional(
            top: 110,
            end: -60,
            child: glow(260, _primaryFixed.withValues(alpha: 0.5)),
          ),
        ],
      ),
    );
  }
}

/// The app's emblem on a navy tile, like the Store header's logo but 80px.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Center(
      child: Semantics(
        label: t.appTitle,
        image: true,
        excludeSemantics: true,
        child: Container(
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: AppPalette.navyGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppShadows.of(context).l2,
          ),
          child: SvgPicture.asset(
            'assets/images/splash_emblem.svg',
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

/// A `secondary` 14/600 text link with a 48px tap height.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              label,
              style: AppTextStyles.labelLg.copyWith(color: colors.secondary),
            ),
          ),
        ),
      ),
    );
  }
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
        _Link(label: t.loginCreateAccount, onTap: onTap),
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

/// A notice at the top of the card: an icon and text on a tinted surface.
class _Notice extends StatelessWidget {
  const _Notice._(this.text, this.kind);

  const _Notice.info(String text) : this._(text, _NoticeKind.info);
  const _Notice.warning(String text) : this._(text, _NoticeKind.warning);
  const _Notice.error(String text) : this._(text, _NoticeKind.error);

  final String text;
  final _NoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (Color surface, Color color, IconData icon) = switch (kind) {
      _NoticeKind.info => (colors.cyanTint, colors.secondary, Symbols.info),
      _NoticeKind.warning => (
        colors.warningSurface,
        colors.warningText,
        Symbols.schedule,
      ),
      _NoticeKind.error => (colors.errorContainer, colors.error, Symbols.error),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: surface, borderRadius: AppRadius.rLg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: AppTextStyles.bodyMd.copyWith(
                  color: kind == _NoticeKind.error ? colors.textPrimary : color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _NoticeKind { info, warning, error }
