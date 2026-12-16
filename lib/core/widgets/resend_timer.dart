// The resend countdown under the code boxes (PLAN §3), from Stitch 10.1.2:
// "إعادة الإرسال بعد 00:45", and once it ends the "أرسل مرة ثانية" link,
// plus "أرسل عبر SMS بدل واتساب" when the code went by WhatsApp.
//
// The countdown starts from the server's `resend_cooldown` (API.md §4.2);
// the app never hard-codes it. It counts wall-clock time (`package:clock`),
// so it stays right if the app was in the background.
//
// The frame draws the countdown and both links at once, and the resend link
// in cyanLight. Here the links appear only when the countdown ends (PLAN
// §3), both in `secondary` (PLAN §0 #5: links are secondary).

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';

/// Counts down [seconds] from [sentAt], then offers [onResend] and, when
/// given, [onSendSms].
///
/// It restarts when [seconds] or [sentAt] changes: pass the new cooldown and
/// send time after each successful send.
class ResendTimer extends StatefulWidget {
  const ResendTimer({
    super.key,
    required this.seconds,
    this.sentAt,
    this.onResend,
    this.onSendSms,
    this.busy = false,
    this.onFinished,
  });

  /// The server's `resend_cooldown`. 0 or less shows the links at once.
  final int seconds;

  /// When the code was sent; defaults to when the timer was built.
  final DateTime? sentAt;

  /// "Send again". `null` hides it.
  final VoidCallback? onResend;

  /// "Send by SMS instead". `null` hides it, for example when the code
  /// already went by SMS.
  final VoidCallback? onSendSms;

  /// A send is in flight: the links are disabled.
  final bool busy;

  /// Called once when the countdown reaches 0.
  final VoidCallback? onFinished;

  /// `m:ss` as `00:45` / `01:30`, in Western digits.
  static String format(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final minutes = (s ~/ 60).toString().padLeft(2, '0');
    final rest = (s % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

  @override
  State<ResendTimer> createState() => _ResendTimerState();
}

class _ResendTimerState extends State<ResendTimer> {
  late DateTime _end;
  Timer? _ticker;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ResendTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seconds != oldWidget.seconds ||
        widget.sentAt != oldWidget.sentAt) {
      _start();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _ticker?.cancel();
    _end = (widget.sentAt ?? clock.now()).add(
      Duration(seconds: widget.seconds),
    );
    _left = _remaining();
    if (_left > 0) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  /// Whole seconds left, rounded up, so 00:00 shows only when it's over.
  int _remaining() {
    final ms = _end.difference(clock.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _tick() {
    final left = _remaining();
    if (left == _left) return;
    setState(() => _left = left);
    if (left == 0) {
      _ticker?.cancel();
      widget.onFinished?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;

    if (_left > 0) {
      final muted = AppTextStyles.bodyMd.copyWith(color: colors.textMuted);
      return Semantics(
        label: t.otpResendInLabel(_left),
        excludeSemantics: true,
        child: Text.rich(
          TextSpan(
            style: muted,
            children: [
              TextSpan(text: t.otpResendIn),
              TextSpan(
                text: ltrIsolate(ResendTimer.format(_left)),
                style: AppTextStyles.labelLg.copyWith(
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          key: const ValueKey('resendCountdown'),
          textAlign: TextAlign.center,
        ),
      );
    }

    final links = [
      if (widget.onResend != null)
        _Link(label: t.otpResend, onTap: widget.busy ? null : widget.onResend),
      if (widget.onSendSms != null)
        _Link(
          label: t.otpSendBySms,
          onTap: widget.busy ? null : widget.onSendSms,
        ),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < links.length; i++) ...[
          if (i > 0)
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '•',
                  style: AppTextStyles.labelMd.copyWith(color: colors.border),
                ),
              ),
            ),
          links[i],
        ],
      ],
    );
  }
}

/// A 12/600 `secondary` text link with a 48px tap height; muted while
/// disabled.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      link: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTextStyles.labelMd.copyWith(
                  color: onTap == null ? colors.textMuted : colors.secondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
