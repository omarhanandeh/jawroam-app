// The OTP method sheet's logic (10.1.1, 10.1.1b): which channel is chosen,
// `POST /auth/otp/send` (API.md §4.2), the rate-limit state from
// `otp_cooldown` / `otp_blocked`, and the code just sent, kept for 10.1.2.

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/keep_alive.dart';
import '../data/auth_repository.dart';
import '../domain/otp.dart';
import 'register_controller.dart';

/// The clock the OTP screens read (`package:clock`, like `ResendTimer`), so
/// a send time and the resend countdown agree. Tests override it.
final otpClockProvider = Provider<DateTime Function()>((ref) => clock.now);

/// What a sheet sends a code for.
@immutable
class OtpSendRequest {
  const OtpSendRequest({
    required this.phone,
    required this.purpose,
    required this.offerWhatsapp,
  });

  /// Sign-up: WhatsApp is offered only when `POST /auth/register` said
  /// `whatsapp_available: true`.
  factory OtpSendRequest.signUp(SignUpDraft draft) => OtpSendRequest(
    phone: draft.phone,
    purpose: OtpPurpose.register,
    offerWhatsapp: draft.whatsappAvailable,
  );

  /// Forgot password: both channels, always. There's no
  /// `whatsapp_available` for this flow; the server falls back to SMS.
  factory OtpSendRequest.reset(String phone) => OtpSendRequest(
    phone: phone,
    purpose: OtpPurpose.reset,
    offerWhatsapp: true,
  );

  /// E.164.
  final String phone;
  final OtpPurpose purpose;

  /// Shows the WhatsApp option (recommended and preselected).
  final bool offerWhatsapp;

  /// The channels the sheet lists, WhatsApp first.
  List<OtpChannel> get channels => [
    if (offerWhatsapp) OtpChannel.whatsapp,
    OtpChannel.sms,
  ];

  @override
  bool operator ==(Object other) =>
      other is OtpSendRequest &&
      other.phone == phone &&
      other.purpose == purpose &&
      other.offerWhatsapp == offerWhatsapp;

  @override
  int get hashCode => Object.hash(phone, purpose, offerWhatsapp);

  @override
  String toString() =>
      'OtpSendRequest($phone, ${purpose.wire}, whatsapp: $offerWhatsapp)';
}

/// Why sending is refused for now (the 10.1.1b banner).
enum OtpLimitKind {
  /// `otp_cooldown`: wait out the 60 s between sends.
  cooldown,

  /// `otp_blocked`: 4 sends in a cycle, blocked for an hour.
  blocked,
}

/// Sending is refused until [until] (UTC).
@immutable
class OtpSendLimit {
  const OtpSendLimit({required this.kind, required this.until});

  final OtpLimitKind kind;
  final DateTime until;

  /// Whole seconds left at [now], rounded up; 0 once it's over.
  int secondsLeft(DateTime now) {
    final left = until.difference(now).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  /// Whole minutes left at [now], rounded up; at least 1 while it lasts.
  int minutesLeft(DateTime now) {
    final seconds = secondsLeft(now);
    return seconds == 0 ? 0 : (seconds / 60).ceil();
  }

  @override
  bool operator ==(Object other) =>
      other is OtpSendLimit && other.kind == kind && other.until == until;

  @override
  int get hashCode => Object.hash(kind, until);

  @override
  String toString() => 'OtpSendLimit(${kind.name}, until: $until)';
}

/// The sheet's state.
@immutable
class OtpSendState {
  const OtpSendState({
    required this.channel,
    this.sending = false,
    this.limit,
    this.failure,
  });

  /// The chosen channel.
  final OtpChannel channel;
  final bool sending;

  /// Set after `otp_cooldown` / `otp_blocked`; the CTA is disabled meanwhile.
  final OtpSendLimit? limit;

  /// Any other failed send (offline, `otp_send_failed`, server error). The
  /// user may try again.
  final ApiException? failure;

  bool get canSend => !sending && limit == null;

  @override
  bool operator ==(Object other) =>
      other is OtpSendState &&
      other.channel == channel &&
      other.sending == sending &&
      other.limit == limit &&
      other.failure?.errorCode == failure?.errorCode;

  @override
  int get hashCode => Object.hash(channel, sending, limit, failure?.errorCode);

  @override
  String toString() =>
      'OtpSendState(${channel.wire}, sending: $sending, limit: $limit, '
      'failure: ${failure?.errorCode})';
}

/// The result of [OtpSendController.send].
sealed class OtpSendOutcome {
  const OtpSendOutcome();
}

/// The code was sent; [challenge] is kept in [otpChallengeProvider].
class OtpSent extends OtpSendOutcome {
  const OtpSent(this.challenge, {this.reused = false});

  final OtpChallenge challenge;

  /// No new code was sent: [challenge] is the one sent earlier, which can
  /// still be typed ([reusableChallenge]).
  final bool reused;
}

/// Sign-up only: someone registered the phone since 10.1 checked it
/// (409 `phone_taken`). The form shows [error] on the phone field.
class OtpPhoneTaken extends OtpSendOutcome {
  const OtpPhoneTaken(this.error);

  final ApiException error;
}

/// Reset only: no account has the phone (404 `account_not_found`), and
/// nothing was sent. 10.2 shows [error] with a "Create account" button.
class OtpAccountNotFound extends OtpSendOutcome {
  const OtpAccountNotFound(this.error);

  final ApiException error;
}

/// "Edit" was tapped: back to the form to change the number.
class OtpEditPhone extends OtpSendOutcome {
  const OtpEditPhone();
}

/// Not sent; the sheet shows the state's limit or failure.
class OtpNotSent extends OtpSendOutcome {
  const OtpNotSent();
}

/// Sends the code for one [OtpSendRequest].
class OtpSendController extends Notifier<OtpSendState> {
  OtpSendController(this.request);

  final OtpSendRequest request;

  @override
  OtpSendState build() => OtpSendState(channel: request.channels.first);

  void select(OtpChannel channel) {
    if (state.sending || !request.channels.contains(channel)) return;
    state = OtpSendState(
      channel: channel,
      limit: state.limit,
      failure: state.failure,
    );
  }

  /// Ends the limit once its time is up, so the CTA comes back.
  void limitEnded() {
    final limit = state.limit;
    if (limit == null || limit.secondsLeft(ref.read(otpClockProvider)()) > 0) {
      return;
    }
    state = OtpSendState(channel: state.channel);
  }

  /// `POST /auth/otp/send` with the chosen channel. Does nothing while a
  /// send is in flight or sending is limited.
  ///
  /// The controller stays alive until the answer is in: a code sent while
  /// the sheet was being closed is still kept in [otpChallengeProvider], so
  /// the form's next submit opens 10.1.2 for it instead of asking for
  /// another ([reusableChallenge]).
  Future<OtpSendOutcome> send() => ref.keepAliveDuring(_send);

  Future<OtpSendOutcome> _send() async {
    if (!state.canSend) return const OtpNotSent();
    final channel = state.channel;
    state = OtpSendState(channel: channel, sending: true);
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .sendOtp(
            phone: request.phone,
            purpose: request.purpose,
            channel: channel,
          );
      final challenge = OtpChallenge(
        purpose: request.purpose,
        phone: result.phone,
        requestedChannel: channel,
        result: result,
        sentAt: ref.read(otpClockProvider)(),
      );
      ref.read(otpChallengeProvider.notifier).set(challenge);
      if (ref.mounted) state = OtpSendState(channel: channel);
      return OtpSent(challenge);
    } on ApiException catch (e) {
      if (request.purpose == OtpPurpose.register &&
          e.errorCode == AuthErrorCode.phoneTaken) {
        if (ref.mounted) state = OtpSendState(channel: channel);
        return OtpPhoneTaken(e);
      }
      if (request.purpose == OtpPurpose.reset &&
          e.errorCode == AuthErrorCode.accountNotFound) {
        if (ref.mounted) state = OtpSendState(channel: channel);
        return OtpAccountNotFound(e);
      }
      if (ref.mounted) {
        state = OtpSendState(
          channel: channel,
          limit: limitFor(e, ref.read(otpClockProvider)()),
          failure: e.isOtpSendLimited ? null : e,
        );
      }
      return const OtpNotSent();
    }
  }

  /// The limit for an `otp_cooldown` / `otp_blocked` error at [now], or
  /// `null` for any other error. A missing timing falls back to the
  /// server's rules (60 s cooldown, 1-hour block).
  static OtpSendLimit? limitFor(ApiException e, DateTime now) {
    switch (e.errorCode) {
      case AuthErrorCode.otpCooldown:
        final seconds = e.resendCooldown ?? OtpSendResult.defaultCooldown;
        return OtpSendLimit(
          kind: OtpLimitKind.cooldown,
          until: now.toUtc().add(Duration(seconds: seconds)),
        );
      case AuthErrorCode.otpBlocked:
        return OtpSendLimit(
          kind: OtpLimitKind.blocked,
          until: e.blockedUntil ?? now.toUtc().add(const Duration(hours: 1)),
        );
      default:
        return null;
    }
  }
}

/// The code already sent for [request], if it can still be typed at [now]:
/// same purpose and phone, and not expired (with [reuseMargin] to spare).
/// The form then opens 10.1.2 for it instead of sending another: a code
/// stays usable after going back to the form (API.md §4.3), and each new
/// one counts towards the 60 s cooldown and the four sends an hour.
OtpChallenge? reusableChallenge(
  OtpChallenge? challenge,
  OtpSendRequest request,
  DateTime now,
) {
  if (challenge == null ||
      challenge.purpose != request.purpose ||
      challenge.phone != request.phone) {
    return null;
  }
  final expires = challenge.sentAt.add(
    Duration(seconds: challenge.result.expiresIn),
  );
  return now.isBefore(expires.subtract(reuseMargin)) ? challenge : null;
}

/// How long a code must still be valid to be offered again: time to type it.
const Duration reuseMargin = Duration(seconds: 30);

/// One sheet's controller, disposed with the sheet.
final otpSendControllerProvider = NotifierProvider.autoDispose
    .family<OtpSendController, OtpSendState, OtpSendRequest>(
      OtpSendController.new,
    );

/// A code that was just sent: what 10.1.2 verifies and resends.
@immutable
class OtpChallenge {
  const OtpChallenge({
    required this.purpose,
    required this.phone,
    required this.requestedChannel,
    required this.result,
    required this.sentAt,
  });

  final OtpPurpose purpose;

  /// E.164, as the server normalised it.
  final String phone;

  /// The channel the user picked.
  final OtpChannel requestedChannel;

  /// The server's answer, with the channel actually used and the timings.
  final OtpSendResult result;

  /// When the answer arrived; the resend countdown starts here.
  final DateTime sentAt;

  /// The channel actually used.
  OtpChannel get channel => result.channel;

  /// The server sent SMS instead of the WhatsApp the user picked.
  bool get fellBackToSms =>
      requestedChannel == OtpChannel.whatsapp && channel == OtpChannel.sms;

  @override
  bool operator ==(Object other) =>
      other is OtpChallenge &&
      other.purpose == purpose &&
      other.phone == phone &&
      other.requestedChannel == requestedChannel &&
      other.result == result &&
      other.sentAt == sentAt;

  @override
  int get hashCode =>
      Object.hash(purpose, phone, requestedChannel, result, sentAt);

  @override
  String toString() => 'OtpChallenge(${purpose.wire}, $result)';
}

/// Holds the last [OtpChallenge] (no secrets: the phone and timings). It
/// isn't auto-disposed, so it survives the sheet closing before 10.1.2
/// opens; 10.1.2 clears it when its flow ends (T-2.9).
class OtpChallengeNotifier extends Notifier<OtpChallenge?> {
  @override
  OtpChallenge? build() => null;

  void set(OtpChallenge challenge) => state = challenge;

  void clear() => state = null;
}

final otpChallengeProvider =
    NotifierProvider<OtpChallengeNotifier, OtpChallenge?>(
      OtpChallengeNotifier.new,
    );
