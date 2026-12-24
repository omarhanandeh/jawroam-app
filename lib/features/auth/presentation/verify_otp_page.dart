// Verify OTP (10.1.2), from Stitch `16965290` "رمز التحقق": a frosted top bar
// with back and the EN/ع pill, then a white card with the `phonelink_lock`
// tile, "أدخل رمز التحقق", the channel line, the phone pill with "تعديل",
// the 6 code boxes with their error, the resend countdown and "تأكيد".
//
// Shared by sign-up (`purpose=register`) and forgot password
// (`purpose=reset`). The code sent by 10.1.1 is in [otpChallengeProvider];
// sign-up's form is in [registrationDraftProvider]. Without them (for
// example after the app was restarted) the page goes back to the start of
// its flow instead of calling the API.
//
// From the frame: links in `secondary` rather than cyanLight (PLAN §0 #5),
// 56px boxes (PLAN §3), and the resend links only once the countdown ends
// (T-2.7). The channel line follows the channel the server actually used.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/otp_input.dart';
import '../../../core/widgets/resend_timer.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/otp.dart';
import 'otp_send_controller.dart';
import 'register_controller.dart';
import 'verify_otp_controller.dart';
import 'widgets/auth_widgets.dart';

/// What 10.1.2 pops with, for the page under it.
enum VerifyReturn {
  /// "تعديل" on the phone pill: change the number.
  editPhone,
}

/// The verify route, `/auth/verify?purpose=register|reset&from=`.
class VerifyOtpPage extends ConsumerStatefulWidget {
  const VerifyOtpPage({super.key, required this.purpose, this.from});

  /// Builds the page from the route's query. The router only opens it with
  /// a known `purpose`.
  factory VerifyOtpPage.fromUri(Uri uri) => VerifyOtpPage(
    purpose:
        OtpPurpose.tryParse(uri.queryParameters['purpose']) ??
        OtpPurpose.register,
    from: AppRoutes.safeFrom(uri.queryParameters['from']),
  );

  final OtpPurpose purpose;

  /// Where to return once signed in; passed on to 10.3.
  final String? from;

  @override
  ConsumerState<VerifyOtpPage> createState() => _VerifyOtpPageState();
}

class _VerifyOtpPageState extends ConsumerState<VerifyOtpPage> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Timer? _ticker;

  /// The last challenge seen, so the page keeps drawing while it leaves
  /// after the challenge was cleared.
  OtpChallenge? _challenge;

  VerifyOtpController get _controller =>
      ref.read(verifyOtpControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _challenge = ref.read(otpChallengeProvider);
    if (!_hasFlow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startAgain();
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  /// The code was sent for this purpose and, for sign-up, the form is
  /// still in memory.
  bool get _hasFlow {
    final challenge = ref.read(otpChallengeProvider);
    if (challenge == null || challenge.purpose != widget.purpose) return false;
    return widget.purpose == OtpPurpose.reset ||
        ref.read(registrationDraftProvider) != null;
  }

  /// The start of this page's flow: 10.1 for sign-up, 10.2 for reset.
  String get _startLocation => _withFrom(
    widget.purpose == OtpPurpose.register
        ? AppRoutes.authRegister
        : AppRoutes.authForgot,
  );

  /// [path], with `?from=` when there's one.
  String _withFrom(String path) => Uri(
    path: path,
    queryParameters: widget.from == null ? null : {'from': widget.from},
  ).toString();

  /// Back to the page under this one, or to the start of the flow when
  /// there's none.
  void _back([VerifyReturn? result]) {
    if (context.canPop()) {
      context.pop(result);
    } else {
      context.go(_startLocation);
    }
  }

  /// No code or form in memory: say so and start the flow again.
  void _startAgain() {
    final t = AppLocalizations.of(context)!;
    if (widget.purpose == OtpPurpose.register) {
      AppToast.show(context, t.verifyStartAgain);
    }
    _back();
  }

  /// Set by a tap on "تأكيد" with digits missing; typing clears it.
  bool _incomplete = false;

  /// "تأكيد" is disabled only while a request is in flight, or when the
  /// code can't be used any more. A tap with digits missing says so under
  /// the boxes.
  Future<void> _verify() async {
    if (_code.text.length != OtpInput.defaultLength) {
      setState(() => _incomplete = true);
      _codeFocus.requestFocus();
      return;
    }
    final outcome = await _controller.verify(_code.text);
    if (!mounted) return;
    switch (outcome) {
      case VerifiedSignedIn():
        // The router leaves `/auth/*` for `from` or the Store.
        break;
      case VerifiedReset():
        context.pushReplacement(_withFrom(AppRoutes.authResetPassword));
      case VerifyBackToForm():
        _back();
      case VerifyCodeGone():
        AppToast.show(context, AppLocalizations.of(context)!.verifyCodeGone);
        _back();
      case VerifyNotDone():
        break;
    }
  }

  Future<void> _resend({OtpChannel? channel}) async {
    final next = await _controller.resend(channel: channel);
    if (!mounted || next == null) return;
    final t = AppLocalizations.of(context)!;
    _code.clear();
    _codeFocus.requestFocus();
    AppToast.show(
      context,
      next.fellBackToSms ? t.otpSentBySms : t.verifyResent,
    );
  }

  void _codeChanged(String code) {
    // Clearing the boxes after a wrong code keeps its message.
    if (code.isNotEmpty) _controller.codeEdited();
    setState(() => _incomplete = false);
  }

  /// Ticks once a second while a resend is limited, for its countdown.
  void _tick(bool limited) {
    if (!limited) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final limit = ref.read(verifyOtpControllerProvider).resendLimit;
      final now = ref.read(otpClockProvider)();
      if (limit == null || limit.secondsLeft(now) == 0) {
        _controller.resendLimitEnded();
      } else {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final state = ref.watch(verifyOtpControllerProvider);
    // Keeps the sign-up form alive while the page is open.
    ref.watch(registrationDraftProvider);
    final challenge = ref.watch(otpChallengeProvider) ?? _challenge;
    if (challenge != null) _challenge = challenge;

    ref.listen(
      verifyOtpControllerProvider.select((s) => s.resendLimit != null),
      (_, limited) => _tick(limited),
    );
    ref.listen(verifyOtpControllerProvider.select((s) => s.codeError), (
      _,
      error,
    ) {
      // A wrong code is cleared, ready to retype.
      if (error == VerifyCodeError.invalid) {
        _code.clear();
        _codeFocus.requestFocus();
      }
    });

    final canConfirm = challenge != null && !state.busy && !state.needsNewCode;
    final now = ref.watch(otpClockProvider)();

    // No way back while the code is being checked: for sign-up that call
    // creates the account, and leaving would drop the user on the form
    // with the account already made.
    return PopScope(
      canPop: !state.verifying,
      child: Scaffold(
        backgroundColor: colors.background,
        extendBodyBehindAppBar: true,
        appBar: AppTopBar(
          frosted: true,
          showBack: true,
          onBack: state.verifying ? () {} : _back,
          actions: const [LanguagePill()],
        ),
        body: SafeArea(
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
                child: challenge == null
                    ? const SizedBox.shrink()
                    : _VerifyCard(
                        children: [
                          if (state.failure case final failure?) ...[
                            AuthNotice.error(_failureText(t, failure)),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          const _LockTile(),
                          const SizedBox(height: AppSpacing.lg),
                          Semantics(
                            header: true,
                            child: Text(
                              t.verifyTitle,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.headlineLg.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _SentLine(channel: challenge.channel),
                          const SizedBox(height: AppSpacing.md),
                          _PhonePill(
                            phone: challenge.phone,
                            onEdit: state.busy
                                ? null
                                : () => _back(VerifyReturn.editPhone),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          OtpInput(
                            controller: _code,
                            focusNode: _codeFocus,
                            autofocus: true,
                            enabled: !state.verifying,
                            errorText:
                                _codeErrorText(t, state) ??
                                (_incomplete ? t.verifyCodeIncomplete : null),
                            onChanged: _codeChanged,
                            onCompleted: (_) => setState(() {}),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ResendTimer(
                            seconds: challenge.result.resendCooldown,
                            sentAt: challenge.sentAt,
                            busy: state.busy || state.resendLimit != null,
                            onResend: () => _resend(),
                            onSendSms: challenge.channel == OtpChannel.whatsapp
                                ? () => _resend(channel: OtpChannel.sms)
                                : null,
                          ),
                          if (state.resendLimit case final limit?) ...[
                            const SizedBox(height: 12),
                            AuthNotice.warning(_limitText(t, limit, now)),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          AppButton.primary(
                            label: t.verifyConfirm,
                            trailingIcon: Symbols.arrow_forward,
                            mirrorIconsInRtl: true,
                            expand: true,
                            loading: state.verifying,
                            onPressed: canConfirm ? _verify : null,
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

  String? _codeErrorText(AppLocalizations t, VerifyOtpState state) =>
      switch (state.codeError) {
        null => null,
        VerifyCodeError.invalid => switch (state.attemptsRemaining) {
          final n? when n > 0 => t.verifyInvalidAttempts(n),
          _ => t.verifyInvalid,
        },
        VerifyCodeError.expired => t.verifyExpired,
        VerifyCodeError.maxAttempts => t.verifyMaxAttempts,
        VerifyCodeError.format => state.codeMessage ?? t.verifyInvalid,
      };

  String _limitText(AppLocalizations t, OtpSendLimit limit, DateTime now) =>
      switch (limit.kind) {
        OtpLimitKind.blocked => t.otpSendBlocked(limit.minutesLeft(now)),
        OtpLimitKind.cooldown => t.otpSendCooldown(limit.secondsLeft(now)),
      };

  String _failureText(AppLocalizations t, ApiException e) =>
      switch (e.errorCode) {
        AuthErrorCode.otpSendFailed => t.otpSendFailed,
        ApiErrorCode.networkError => t.errorOfflineMessage,
        _ => e.message ?? t.errorGenericMessage,
      };
}

/// The frame's card: white, radius 16, 24px padding, a 1px border and a
/// soft shadow; its content centred.
class _VerifyCard extends StatelessWidget {
  const _VerifyCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rXl,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// The 64px `phonelink_lock` tile, on the frame's pale blue at 40%.
class _LockTile extends StatelessWidget {
  const _LockTile();

  /// The frame's `primary-fixed`; only used here and in [AuthGlows].
  static const Color _primaryFixed = Color(0xFFD5E3FF);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: _primaryFixed.withValues(alpha: 0.4),
          borderRadius: AppRadius.rXl,
        ),
        child: Icon(Symbols.phonelink_lock, size: 32, color: colors.primary),
      ),
    );
  }
}

/// "بعتنالك رمز من 6 أرقام على واتساب", with the WhatsApp logo, or the SMS
/// line with the `sms` icon.
class _SentLine extends StatelessWidget {
  const _SentLine({required this.channel});

  final OtpChannel channel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final whatsapp = channel == OtpChannel.whatsapp;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (whatsapp)
          WhatsAppLogo(size: 16, color: colors.whatsapp)
        else
          Icon(Symbols.sms, size: 16, color: colors.secondary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            whatsapp ? t.verifySentWhatsapp : t.verifySentSms,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        ),
      ],
    );
  }
}

/// The phone ("+962 79 123 4567", LTR), a divider and "تعديل" in a pill.
/// The whole pill is the Edit button, with a 48px tap height.
class _PhonePill extends StatelessWidget {
  const _PhonePill({required this.phone, required this.onEdit});

  final String phone;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final number = '+${JordanPhone.callingCode} ${JordanPhone.format(phone)}';
    return Center(
      child: Semantics(
        button: true,
        label: '$number, ${t.otpSheetEditPhoneLabel}',
        excludeSemantics: true,
        child: InkWell(
          key: const ValueKey('verifyPhonePill'),
          onTap: onEdit,
          borderRadius: AppRadius.rFull,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceLow,
                  borderRadius: AppRadius.rFull,
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Shrinks (and wraps) rather than overflow at large text.
                    Flexible(
                      child: Text(
                        number,
                        textDirection: TextDirection.ltr,
                        style: AppTextStyles.labelLg.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(width: 1, height: 14, color: colors.border),
                    const SizedBox(width: 10),
                    Text(
                      t.otpSheetEditPhone,
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.secondary,
                      ),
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
}
