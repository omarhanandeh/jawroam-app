// Forgot password (10.2), from Stitch `d21dd276` "نسيت كلمة المرور": a
// frosted top bar with back and the EN/ع pill, the teal lock badge,
// "نسيت كلمة السر؟" and its subtitle, then a white card with the phone
// field, "متابعة" and "رجوع لتسجيل الدخول", and the WhatsApp help row under
// the card.
//
// The frame's country chevron on the phone is left out (PLAN §0 #13), and
// the help row's chat icon is the WhatsApp logo (PLAN §1.3).
//
// Nothing is sent from here: "متابعة" opens the OTP sheet (10.1.1) with
// both channels and `purpose=reset`, then 10.1.2, which opens 10.3 once the
// code is right. A phone with no account (404 `account_not_found`, API.md
// §4.2) closes the sheet and shows the server's message at the top of the
// card, with a "Create account" button that takes the number to sign-up.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../../core/utils/reveal.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import 'otp_method_sheet.dart';
import 'otp_send_controller.dart';
import 'register_page.dart';
import 'verify_otp_page.dart';
import 'widgets/auth_widgets.dart';

/// The forgot-password route, `/auth/forgot?from=`.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key, this.from});

  /// Builds the page from the route's query.
  factory ForgotPasswordPage.fromUri(Uri uri) =>
      ForgotPasswordPage(from: AppRoutes.safeFrom(uri.queryParameters['from']));

  /// Where to return once signed in (10.3 signs the user in); passed on to
  /// 10.1.2 and 10.3.
  final String? from;

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  bool _opening = false;

  /// `account_not_found` for the number in the field; cleared when it
  /// changes.
  ApiException? _notFound;
  String _lastPhone = '';

  @override
  void initState() {
    super.initState();
    _phone.addListener(() {
      setState(() {
        if (_phone.text != _lastPhone) _notFound = null;
        _lastPhone = _phone.text;
      });
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  final _phoneKey = GlobalKey();

  /// Set by a tap on the button with the number missing or wrong. From
  /// then on the field shows what's wrong with it, until it's right.
  bool _showProblems = false;

  String? _phoneProblem(AppLocalizations t) => _phone.text.trim().isEmpty
      ? t.phoneRequired
      : (JordanPhone.isValid(_phone.text) ? null : t.phoneInvalid);

  /// "متابعة" is never disabled: it only opens the sheet, which sends the
  /// code and shows the progress. A tap with the number missing or wrong
  /// says so under the field.
  Future<void> _submit() async {
    if (_opening) return;
    final phone = JordanPhone.toE164(_phone.text);
    if (phone == null || _phoneProblem(AppLocalizations.of(context)!) != null) {
      setState(() => _showProblems = true);
      revealProblem(_phoneKey);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _opening = true;
      _notFound = null;
    });
    try {
      final outcome = await sendOrReuseOtp(
        context,
        OtpSendRequest.reset(phone),
      );
      if (!mounted) return;
      switch (outcome) {
        case OtpSent(:final challenge, :final reused):
          final back = await openVerifyOtp(
            context,
            challenge,
            from: widget.from,
            reused: reused,
          );
          if (back == VerifyReturn.editPhone && mounted) _focusPhone();
        case OtpEditPhone():
          _focusPhone();
        case OtpAccountNotFound(:final error):
          setState(() => _notFound = error);
        // Sign-up only: reset never refuses a phone.
        case OtpPhoneTaken() || OtpNotSent() || null:
          break;
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Focuses the phone field with its text selected, ready to retype.
  void _focusPhone() {
    _phoneFocus.requestFocus();
    _phone.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _phone.text.length,
    );
  }

  /// Back to login: pop when login is under this page, otherwise open it.
  void _toLogin([BackToLogin? result]) {
    if (context.canPop()) {
      context.pop(result);
    } else {
      context.go(
        AppRoutes.loginLocation(from: widget.from),
        extra: result?.phone,
      );
    }
  }

  /// Opens sign-up with the number filled in. When it goes back to login,
  /// this page leaves too, passing the phone on.
  Future<void> _createAccount() async {
    final back = await context.push<BackToLogin>(
      Uri(
        path: AppRoutes.authRegister,
        queryParameters: {'from': ?widget.from},
      ).toString(),
      extra: JordanPhone.toE164(_phone.text),
    );
    if (back != null && mounted) _toLogin(back);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    // Signed in (from 11.4) there's an account already, and the router
    // keeps sign-up closed: the message alone.
    final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn));

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        frosted: true,
        showBack: true,
        onBack: _toLogin,
        actions: const [LanguagePill()],
      ),
      // With extendBodyBehindAppBar, SafeArea already leaves room for the
      // bar, so the badge starts 16px under it, as in the frame.
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _LockBadge()),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    t.forgotTitle,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineLg.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    t.forgotSubtitle,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AuthCard(
                    children: [
                      if (_notFound case final error?)
                        AuthNotice.error(
                          error.message ?? t.accountNotFoundFallback,
                          actionLabel: t.accountNotFoundCreate,
                          onAction: signedIn ? null : _createAccount,
                        ),
                      PhoneField(
                        key: _phoneKey,
                        controller: _phone,
                        focusNode: _phoneFocus,
                        label: t.phoneLabel,
                        errorText: _showProblems ? _phoneProblem(t) : null,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                      ),
                      AppButton.primary(
                        label: t.forgotContinue,
                        trailingIcon: Symbols.arrow_forward,
                        mirrorIconsInRtl: true,
                        expand: true,
                        onPressed: _submit,
                      ),
                      Center(
                        child: _BackToLoginLink(
                          label: t.forgotBackToLogin,
                          onTap: _toLogin,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const WhatsAppSupportCard.help(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 80px badge: two `secondaryContainer` circles (40 % and 70 %) with
/// a filled teal `lock_reset`, and a white 24px spark at the top end.
class _LockBadge extends StatelessWidget {
  const _LockBadge();

  static const Color _secondaryContainer = Color(0xFF74EEFD);
  static const Color _goldGlow = Color(0xFFF7CA65);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final shadow = AppShadows.of(context).l1;
    return ExcludeSemantics(
      child: SizedBox.square(
        key: const ValueKey('forgotLockBadge'),
        dimension: 80,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _secondaryContainer.withValues(alpha: 0.4),
                boxShadow: shadow,
              ),
              alignment: Alignment.center,
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _secondaryContainer.withValues(alpha: 0.7),
                ),
                child: Icon(
                  Symbols.lock_reset,
                  size: 32,
                  fill: 1,
                  color: colors.secondary,
                ),
              ),
            ),
            // The frame's `-right-1` is physical: top right in both
            // directions.
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                  boxShadow: shadow,
                ),
                child: const Icon(
                  Symbols.bolt,
                  size: 14,
                  fill: 1,
                  color: _goldGlow,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "رجوع لتسجيل الدخول": a `secondary` 14/600 link with a back arrow that
/// points to the start side, and a 48px tap height.
class _BackToLoginLink extends StatelessWidget {
  const _BackToLoginLink({required this.label, required this.onTap});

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
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Symbols.arrow_back has matchTextDirection: right in RTL.
                Icon(Symbols.arrow_back, size: 18, color: colors.secondary),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    label,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
