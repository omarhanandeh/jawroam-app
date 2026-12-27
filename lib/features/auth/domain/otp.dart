// OTP purposes, channels and the `POST /auth/otp/send` result (API.md §4.2,
// §4.3), and the OTP timing carried by error responses.

import '../../../core/models/json_read.dart';
import '../../../core/network/api_exception.dart';

/// What the code is for: verifying the phone at sign-up, or a password reset.
enum OtpPurpose {
  register('register'),
  reset('reset');

  const OtpPurpose(this.wire);

  /// The `purpose` value the API takes.
  final String wire;

  /// The purpose for [value], or `null` when it isn't one (for example an
  /// unknown route query).
  static OtpPurpose? tryParse(Object? value) {
    for (final purpose in values) {
      if (purpose.wire == value) return purpose;
    }
    return null;
  }
}

/// How the code is sent.
enum OtpChannel {
  sms('sms'),
  whatsapp('whatsapp');

  const OtpChannel(this.wire);

  /// The `channel` value the API takes and returns.
  final String wire;

  /// The channel for [value]. The server falls back to SMS when WhatsApp
  /// isn't available, so a missing or unknown value is [sms].
  static OtpChannel parse(Object? value) {
    for (final channel in values) {
      if (channel.wire == value) return channel;
    }
    return sms;
  }
}

/// `data` of a successful `POST /auth/otp/send`.
class OtpSendResult {
  const OtpSendResult({
    required this.phone,
    required this.channel,
    required this.expiresIn,
    required this.resendCooldown,
    required this.sendsRemaining,
    this.blockedUntil,
  });

  /// Parses the send result. Throws [FormatException] when `phone` is
  /// missing. Missing timings default to the server's rules (code valid for
  /// 300 s, 60 s cooldown); a missing `sends_remaining` is `null`.
  factory OtpSendResult.fromJson(Map<String, dynamic> json) {
    final phone = readNonEmptyString(json['phone']);
    if (phone == null) throw FormatException('Invalid OTP send: $json');
    final blockedUntil = readString(json['blocked_until']);
    return OtpSendResult(
      phone: phone,
      channel: OtpChannel.parse(json['channel']),
      expiresIn: readInt(json['expires_in']) ?? defaultExpiresIn,
      resendCooldown: readInt(json['resend_cooldown']) ?? defaultCooldown,
      sendsRemaining: readInt(json['sends_remaining']),
      blockedUntil: blockedUntil == null
          ? null
          : DateTime.tryParse(blockedUntil)?.toUtc(),
    );
  }

  /// The server's code lifetime, used only when the response has none.
  static const int defaultExpiresIn = 300;

  /// The server's cooldown, used only when the response has none.
  static const int defaultCooldown = 60;

  /// E.164, as the server normalised it.
  final String phone;

  /// The channel actually used (WhatsApp may fall back to SMS).
  final OtpChannel channel;

  /// Seconds until the code expires.
  final int expiresIn;

  /// Seconds until the next send is allowed. Drives the resend countdown.
  final int resendCooldown;

  /// Sends left before the 1-hour block, or `null` when unknown.
  final int? sendsRemaining;

  /// Always `null` on success; kept so the shape matches the error.
  final DateTime? blockedUntil;

  @override
  bool operator ==(Object other) =>
      other is OtpSendResult &&
      other.phone == phone &&
      other.channel == channel &&
      other.expiresIn == expiresIn &&
      other.resendCooldown == resendCooldown &&
      other.sendsRemaining == sendsRemaining &&
      other.blockedUntil == blockedUntil;

  @override
  int get hashCode => Object.hash(
    phone,
    channel,
    expiresIn,
    resendCooldown,
    sendsRemaining,
    blockedUntil,
  );

  @override
  String toString() =>
      'OtpSendResult($phone, ${channel.wire}, cooldown: $resendCooldown)';
}

/// The auth error codes the app branches on (API.md §4).
abstract final class AuthErrorCode {
  static const String phoneTaken = 'phone_taken';
  static const String emailTaken = 'email_taken';
  static const String accountNotFound = 'account_not_found';
  static const String invalidCredentials = 'invalid_credentials';
  static const String tooManyAttempts = 'too_many_attempts';
  static const String invalidResetToken = 'invalid_reset_token';
  static const String otpCooldown = 'otp_cooldown';
  static const String otpBlocked = 'otp_blocked';
  static const String otpSendFailed = 'otp_send_failed';
  static const String otpInvalid = 'otp_invalid';
  static const String otpExpired = 'otp_expired';
  static const String otpMaxAttempts = 'otp_max_attempts';
  static const String otpNotFound = 'otp_not_found';
}

/// The OTP values in an error's `data` (API.md §4.2, §4.3).
extension OtpApiException on ApiException {
  /// `data.resend_cooldown` in seconds, on `otp_cooldown`; otherwise `null`.
  int? get resendCooldown => dataInt('resend_cooldown');

  /// `data.blocked_until` (UTC), on `otp_blocked`; otherwise `null`.
  DateTime? get blockedUntil => dataDateTime('blocked_until');

  /// `data.attempts_remaining`, on `otp_invalid`; otherwise `null`.
  int? get attemptsRemaining => dataInt('attempts_remaining');

  /// Whether sending is refused for now (the 10.1.1b banner).
  bool get isOtpSendLimited =>
      errorCode == AuthErrorCode.otpCooldown ||
      errorCode == AuthErrorCode.otpBlocked;
}
