// The OTP method sheet (10.1.1) and its rate-limited state (10.1.1b), from
// Stitch `e5cd5274` and `e0609c0e`: "كيف بدك يوصلك رمز التحقق؟", the phone
// chip with "تعديل", the WhatsApp (recommended) and SMS cards, the amber
// "try again in N" banner and "أرسل الرمز".
//
// The frames' cyan (`#00B4D8`, `#14B8A6`) selection uses the app's
// SelectableOptionCard (accent, PLAN §0 #5), the 48×6 handle the shared 40×4
// one (PLAN §1.3), and the 52px CTA the app's 48px (PLAN §0 #6). The banner
// counts down and the CTA comes back once the time is up.

import 'dart:async';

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
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/selectable_option_card.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/otp.dart';
import 'otp_send_controller.dart';
import 'register_controller.dart';
import 'register_page.dart';
import 'verify_otp_page.dart';
import 'widgets/auth_widgets.dart';

/// Opens the sheet for [request]. Returns [OtpSent] once a code was sent,
/// [OtpPhoneTaken] when sign-up's phone was taken meanwhile,
/// [OtpAccountNotFound] when reset's phone has no account, [OtpEditPhone] when "Edit" was tapped, and `null` when the sheet was closed.
Future<OtpSendOutcome?> showOtpMethodSheet(
  BuildContext context,
  OtpSendRequest request,
) => showAppSheet<OtpSendOutcome>(
  context: context,
  title: AppLocalizations.of(context)!.otpSheetTitle,
  child: OtpMethodSheet(request: request),
);

/// [OtpSent] for the code already sent for [request] when it can still be
/// typed ([reusableChallenge]): the user went back from 10.1.2 to the form
/// and submitted it again, and the same code still works (API.md §4.3).
/// Otherwise opens the sheet ([showOtpMethodSheet]) to send one.
Future<OtpSendOutcome?> sendOrReuseOtp(
  BuildContext context,
  OtpSendRequest request,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final kept = reusableChallenge(
    container.read(otpChallengeProvider),
    request,
    container.read(otpClockProvider)(),
  );
  if (kept != null) return OtpSent(kept, reused: true);
  return showOtpMethodSheet(context, request);
}

/// Sign-up's `onChecked` (T-2.6): opens the sheet for [draft], then 10.1.2
/// once the code is sent. A phone taken meanwhile goes back to the form
/// with the error on the phone field. Returns [SignUpReturn.editPhone] when
/// "Edit" was tapped on the sheet or on 10.1.2, so the form focuses its
/// phone field.
Future<SignUpReturn?> openSignUpOtpSheet(
  BuildContext context,
  SignUpDraft draft, {
  String? from,
}) async {
  final outcome = await sendOrReuseOtp(context, OtpSendRequest.signUp(draft));
  if (!context.mounted) return null;
  switch (outcome) {
    case OtpSent(:final challenge, :final reused):
      final back = await openVerifyOtp(
        context,
        challenge,
        from: from,
        reused: reused,
      );
      if (back == VerifyReturn.editPhone) return SignUpReturn.editPhone;
    case OtpPhoneTaken(:final error):
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(registerControllerProvider.notifier).showError(error);
    case OtpEditPhone():
      return SignUpReturn.editPhone;
    // Reset only: sign-up never gets it.
    case OtpAccountNotFound() || OtpNotSent() || null:
      break;
  }
  return null;
}

/// Opens 10.1.2 for [challenge], first telling the user when the server
/// sent SMS instead of the WhatsApp they picked (not for a [reused] code). Completes with what 10.1.2
/// pops ([VerifyReturn.editPhone] after "تعديل").
Future<VerifyReturn?> openVerifyOtp(
  BuildContext context,
  OtpChallenge challenge, {
  String? from,
  bool reused = false,
}) {
  // A reused code was announced when it was sent.
  if (challenge.fellBackToSms && !reused) {
    AppToast.show(
      context,
      AppLocalizations.of(context)!.otpSentBySms,
      icon: Symbols.sms,
      duration: const Duration(seconds: 4),
    );
  }
  return context.push<VerifyReturn>(
    AppRoutes.verifyLocation(purpose: challenge.purpose, from: from),
  );
}

/// The sheet's content, under the [AppBottomSheet] title.
class OtpMethodSheet extends ConsumerStatefulWidget {
  const OtpMethodSheet({super.key, required this.request});

  final OtpSendRequest request;

  @override
  ConsumerState<OtpMethodSheet> createState() => _OtpMethodSheetState();
}

class _OtpMethodSheetState extends ConsumerState<OtpMethodSheet> {
  Timer? _ticker;

  OtpSendController get _controller =>
      ref.read(otpSendControllerProvider(widget.request).notifier);

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Ticks once a second while a limit lasts, for the banner's countdown.
  void _tick(bool limited) {
    if (!limited) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final limit = ref.read(otpSendControllerProvider(widget.request)).limit;
      final now = ref.read(otpClockProvider)();
      if (limit == null || limit.secondsLeft(now) == 0) {
        _controller.limitEnded();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _send() async {
    final outcome = await _controller.send();
    if (!mounted) return;
    if (outcome is OtpSent ||
        outcome is OtpPhoneTaken ||
        outcome is OtpAccountNotFound) {
      Navigator.of(context).pop(outcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final provider = otpSendControllerProvider(widget.request);
    final state = ref.watch(provider);
    final now = ref.watch(otpClockProvider)();
    ref.listen(provider.select((s) => s.limit != null), (_, limited) {
      _tick(limited);
    });

    final notice = switch ((state.limit, state.failure)) {
      (final OtpSendLimit limit, _) => _LimitBanner(_limitText(t, limit, now)),
      (_, final ApiException failure) => AuthNotice.error(
        _failureText(t, failure),
      ),
      _ => null,
    };

    // Back and the scrim wait for a send in flight: its code would arrive
    // with no screen to type it on.
    return PopScope(
      canPop: !state.sending,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PhoneLine(
            phone: widget.request.phone,
            onEdit: () => Navigator.of(context).pop(const OtpEditPhone()),
          ),
          // The row is 48px for the "Edit" tap target, 12px taller than the
          // chip: 8px more makes the frame's 20px gap under the chip.
          const SizedBox(height: AppSpacing.sm),
          for (final (i, channel) in widget.request.channels.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            _ChannelCard(
              channel: channel,
              selected: state.channel == channel,
              onTap: state.sending ? null : () => _controller.select(channel),
            ),
          ],
          if (notice != null) ...[
            const SizedBox(height: AppSpacing.md),
            notice,
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: AppSpacing.xl),
          AppButton.primary(
            label: t.otpSendCode,
            trailingIcon: Symbols.arrow_forward,
            mirrorIconsInRtl: true,
            expand: true,
            loading: state.sending,
            onPressed: state.canSend ? _send : null,
          ),
        ],
      ),
    );
  }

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

/// The phone chip ("+962 79 123 4567", always LTR) and the "تعديل" link.
class _PhoneLine extends StatelessWidget {
  const _PhoneLine({required this.phone, required this.onEdit});

  final String phone;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Row(
      children: [
        Container(
          key: const ValueKey('otpPhoneChip'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: AppRadius.rMd,
          ),
          child: Text(
            '+${JordanPhone.callingCode} ${JordanPhone.format(phone)}',
            textDirection: TextDirection.ltr,
            style: AppTextStyles.labelMd.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(width: 4),
        Semantics(
          link: true,
          label: t.otpSheetEditPhoneLabel,
          excludeSemantics: true,
          child: InkWell(
            onTap: onEdit,
            borderRadius: AppRadius.rMd,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    t.otpSheetEditPhone,
                    style: AppTextStyles.labelMd.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A 72px channel card with its 40px tinted icon circle.
class _ChannelCard extends StatelessWidget {
  const _ChannelCard({
    required this.channel,
    required this.selected,
    required this.onTap,
  });

  final OtpChannel channel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final whatsapp = channel == OtpChannel.whatsapp;
    return SelectableOptionCard(
      key: ValueKey('otpChannel-${channel.wire}'),
      minHeight: 72,
      title: whatsapp ? t.otpChannelWhatsapp : t.otpChannelSms,
      subtitle: whatsapp ? t.otpChannelWhatsappHint : t.otpChannelSmsHint,
      badge: whatsapp ? t.otpChannelRecommended : null,
      selected: selected,
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (whatsapp ? colors.whatsapp : colors.primary).withValues(
            alpha: whatsapp ? 0.15 : 0.10,
          ),
        ),
        child: whatsapp
            ? WhatsAppLogo(size: 24, color: colors.whatsapp)
            : Icon(Symbols.sms, size: 22, color: colors.primary),
      ),
    );
  }
}

/// The 10.1.1b banner: amber, a `schedule` icon and "try again in N".
class _LimitBanner extends StatelessWidget {
  const _LimitBanner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('otpLimitBanner'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.warningSurface,
          borderRadius: AppRadius.rLg,
          border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Symbols.schedule, size: 18, color: colors.warning),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: AppTextStyles.bodyMd.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.warningText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
