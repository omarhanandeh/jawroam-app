// Verify OTP (10.1.2): `POST /auth/otp/verify` for sign-up and password reset
// (API.md §4.3), resends with `POST /auth/otp/send` (§4.2), and the reset
// token kept for New password (10.3).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/keep_alive.dart';
import '../data/auth_repository.dart';
import '../domain/auth_result.dart';
import '../domain/otp.dart';
import 'otp_send_controller.dart';
import 'register_controller.dart';

/// Why the code wasn't accepted, shown under the boxes.
enum VerifyCodeError {
  /// `otp_invalid`, with `attempts_remaining` when the server gave it.
  invalid,

  /// `otp_expired`: a new code is needed.
  expired,

  /// `otp_max_attempts`: a new code is needed.
  maxAttempts,

  /// A 422 on the `code` field.
  format,
}

/// The page's state.
@immutable
class VerifyOtpState {
  const VerifyOtpState({
    this.verifying = false,
    this.resending = false,
    this.codeError,
    this.attemptsRemaining,
    this.codeMessage,
    this.resendLimit,
    this.failure,
  });

  final bool verifying;
  final bool resending;

  /// Shown under the boxes, which turn red.
  final VerifyCodeError? codeError;

  /// With [VerifyCodeError.invalid], the tries left (`null` when unknown).
  final int? attemptsRemaining;

  /// With [VerifyCodeError.format], the server's message.
  final String? codeMessage;

  /// A resend refused with `otp_cooldown` / `otp_blocked`.
  final OtpSendLimit? resendLimit;

  /// Any other failure (offline, server error, `otp_send_failed`), shown as
  /// a notice at the top of the card.
  final ApiException? failure;

  bool get busy => verifying || resending;

  /// The code can't be used any more: "Confirm" waits for a new one.
  bool get needsNewCode =>
      codeError == VerifyCodeError.expired ||
      codeError == VerifyCodeError.maxAttempts;

  @override
  bool operator ==(Object other) =>
      other is VerifyOtpState &&
      other.verifying == verifying &&
      other.resending == resending &&
      other.codeError == codeError &&
      other.attemptsRemaining == attemptsRemaining &&
      other.codeMessage == codeMessage &&
      other.resendLimit == resendLimit &&
      other.failure?.errorCode == failure?.errorCode;

  @override
  int get hashCode => Object.hash(
    verifying,
    resending,
    codeError,
    attemptsRemaining,
    codeMessage,
    resendLimit,
    failure?.errorCode,
  );

  @override
  String toString() =>
      'VerifyOtpState(verifying: $verifying, resending: $resending, '
      'codeError: $codeError, failure: ${failure?.errorCode})';
}

/// What [VerifyOtpController.verify] leads to.
sealed class VerifyOutcome {
  const VerifyOutcome();
}

/// Sign-up: the account was created and the user is signed in. The router
/// then leaves `/auth/*` for `from` or the Store.
class VerifiedSignedIn extends VerifyOutcome {
  const VerifiedSignedIn();
}

/// Reset: the token is kept in [passwordResetProvider]; open 10.3.
class VerifiedReset extends VerifyOutcome {
  const VerifiedReset();
}

/// Sign-up: the server refused the form (`email_taken`, `phone_taken`,
/// `validation_failed`); 10.1 already shows the error on its field.
class VerifyBackToForm extends VerifyOutcome {
  const VerifyBackToForm();
}

/// `otp_not_found`: there's no code to check; start again from 10.1 / 10.2.
class VerifyCodeGone extends VerifyOutcome {
  const VerifyCodeGone();
}

/// Not verified; the state says why.
class VerifyNotDone extends VerifyOutcome {
  const VerifyNotDone();
}

/// Checks the code of the current [OtpChallenge] and resends it.
class VerifyOtpController extends Notifier<VerifyOtpState> {
  @override
  VerifyOtpState build() => const VerifyOtpState();

  DateTime _now() => ref.read(otpClockProvider)();

  /// Clears the code's error once the user types again. A code that can't
  /// be used any more keeps its message until a new one is sent.
  void codeEdited() {
    if (state.busy || state.needsNewCode) return;
    if (state.codeError == null && state.failure == null) return;
    state = VerifyOtpState(resendLimit: state.resendLimit);
  }

  /// `POST /auth/otp/verify` with [code]. For sign-up the kept draft is sent
  /// with it; without a challenge (or, for sign-up, a draft) it returns
  /// [VerifyCodeGone] without calling the API.
  ///
  /// The controller stays alive until the answer is in, so an account the
  /// server created is always signed in, even if the page is gone.
  Future<VerifyOutcome> verify(String code) =>
      ref.keepAliveDuring(() => _verify(code));

  Future<VerifyOutcome> _verify(String code) async {
    if (state.busy || state.needsNewCode) return const VerifyNotDone();
    final challenge = ref.read(otpChallengeProvider);
    final signUp = ref.read(registrationDraftProvider);
    if (challenge == null ||
        (challenge.purpose == OtpPurpose.register && signUp == null)) {
      return const VerifyCodeGone();
    }
    state = VerifyOtpState(verifying: true, resendLimit: state.resendLimit);
    // Keep the draft alive across the call, even if the form goes away.
    final keep = ref.listen(registrationDraftProvider, (_, _) {});
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .verifyOtp(
            phone: challenge.phone,
            code: code,
            purpose: challenge.purpose,
            draft: signUp?.draft,
          );
      switch (result) {
        case OtpVerifiedRegister(:final auth):
          ref.read(otpChallengeProvider.notifier).clear();
          ref.read(registrationDraftProvider.notifier).clear();
          await ref.read(sessionProvider.notifier).signInWith(auth);
          return const VerifiedSignedIn();
        case OtpVerifiedReset(:final resetToken):
          ref.read(otpChallengeProvider.notifier).clear();
          ref
              .read(passwordResetProvider.notifier)
              .set(PasswordReset(phone: challenge.phone, token: resetToken));
          return const VerifiedReset();
      }
    } on ApiException catch (e) {
      return _failed(e, challenge.purpose);
    } finally {
      keep.close();
      if (ref.mounted && state.verifying) {
        state = VerifyOtpState(resendLimit: state.resendLimit);
      }
    }
  }

  VerifyOutcome _failed(ApiException e, OtpPurpose purpose) {
    VerifyOtpState next;
    switch (e.errorCode) {
      case AuthErrorCode.otpInvalid:
        next = VerifyOtpState(
          codeError: VerifyCodeError.invalid,
          attemptsRemaining: e.attemptsRemaining,
        );
      case AuthErrorCode.otpExpired:
        next = const VerifyOtpState(codeError: VerifyCodeError.expired);
      case AuthErrorCode.otpMaxAttempts:
        next = const VerifyOtpState(codeError: VerifyCodeError.maxAttempts);
      case AuthErrorCode.otpNotFound:
        ref.read(otpChallengeProvider.notifier).clear();
        return const VerifyCodeGone();
      case ApiErrorCode.validationFailed when e.fieldError('code') != null:
        next = VerifyOtpState(
          codeError: VerifyCodeError.format,
          codeMessage: e.fieldError('code'),
        );
      case AuthErrorCode.emailTaken ||
              AuthErrorCode.phoneTaken ||
              ApiErrorCode.validationFailed
          when purpose == OtpPurpose.register:
        ref.read(registerControllerProvider.notifier).showError(e);
        return const VerifyBackToForm();
      default:
        next = VerifyOtpState(failure: e);
    }
    if (ref.mounted) {
      state = VerifyOtpState(
        codeError: next.codeError,
        attemptsRemaining: next.attemptsRemaining,
        codeMessage: next.codeMessage,
        failure: next.failure,
        resendLimit: state.resendLimit,
      );
    }
    return const VerifyNotDone();
  }

  /// Sends a new code, by [channel] or by the channel the user picked last.
  /// Returns the new challenge, or `null` when the send failed (the state
  /// says why).
  Future<OtpChallenge?> resend({OtpChannel? channel}) =>
      ref.keepAliveDuring(() => _resend(channel));

  Future<OtpChallenge?> _resend(OtpChannel? channel) async {
    final challenge = ref.read(otpChallengeProvider);
    if (state.busy || challenge == null) return null;
    final use = channel ?? challenge.requestedChannel;
    state = VerifyOtpState(
      resending: true,
      codeError: state.codeError,
      attemptsRemaining: state.attemptsRemaining,
      codeMessage: state.codeMessage,
    );
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .sendOtp(
            phone: challenge.phone,
            purpose: challenge.purpose,
            channel: use,
          );
      final next = OtpChallenge(
        purpose: challenge.purpose,
        phone: result.phone,
        requestedChannel: use,
        result: result,
        sentAt: _now(),
      );
      ref.read(otpChallengeProvider.notifier).set(next);
      if (ref.mounted) state = const VerifyOtpState();
      return next;
    } on ApiException catch (e) {
      if (ref.mounted) {
        final limit = OtpSendController.limitFor(e, _now());
        state = VerifyOtpState(
          codeError: state.codeError,
          attemptsRemaining: state.attemptsRemaining,
          codeMessage: state.codeMessage,
          resendLimit: limit,
          failure: limit == null ? e : null,
        );
      }
      return null;
    }
  }

  /// Ends a resend limit once its time is up.
  void resendLimitEnded() {
    final limit = state.resendLimit;
    if (limit == null || limit.secondsLeft(_now()) > 0) return;
    state = VerifyOtpState(
      codeError: state.codeError,
      attemptsRemaining: state.attemptsRemaining,
      codeMessage: state.codeMessage,
      failure: state.failure,
    );
  }
}

/// The page's controller, disposed with the page.
final verifyOtpControllerProvider =
    NotifierProvider.autoDispose<VerifyOtpController, VerifyOtpState>(
      VerifyOtpController.new,
    );

/// A verified reset: the phone and its one-time token for
/// `POST /auth/reset-password` (10.3, T-2.11).
@immutable
class PasswordReset {
  const PasswordReset({required this.phone, required this.token});

  /// E.164.
  final String phone;
  final ResetToken token;

  @override
  bool operator ==(Object other) =>
      other is PasswordReset && other.phone == phone && other.token == token;

  @override
  int get hashCode => Object.hash(phone, token);

  // The token is a secret: keep it out of logs.
  @override
  String toString() => 'PasswordReset($phone)';
}

/// Holds the [PasswordReset] **in memory only** between 10.1.2 and 10.3.
/// 10.3 clears it once the password is saved (T-2.11).
class PasswordResetNotifier extends Notifier<PasswordReset?> {
  @override
  PasswordReset? build() => null;

  void set(PasswordReset reset) => state = reset;

  void clear() => state = null;
}

final passwordResetProvider =
    NotifierProvider<PasswordResetNotifier, PasswordReset?>(
      PasswordResetNotifier.new,
    );
