// What the sign-in endpoints return: a token and a user (API.md §4.3, §4.4,
// §4.5), the one-time reset token (§4.3, purpose `reset`), and `/auth/me`
// (§4.7).

import '../../../core/models/json_read.dart';
import '../../../core/models/user.dart';

/// `data` of `POST /auth/login`, `POST /auth/otp/verify` with purpose
/// `register`, and `POST /auth/reset-password`.
class AuthResult {
  const AuthResult({required this.token, required this.user});

  /// Parses `{token, user}`. Throws [FormatException] when either is missing
  /// or the user is invalid.
  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final token = readNonEmptyString(json['token']);
    final user = readMap(json['user']);
    if (token == null || user == null) {
      throw const FormatException('Invalid auth result');
    }
    return AuthResult(token: token, user: User.fromJson(user));
  }

  /// An opaque Sanctum token (API.md §1.6). Never parsed.
  final String token;
  final User user;

  @override
  bool operator ==(Object other) =>
      other is AuthResult && other.token == token && other.user == user;

  @override
  int get hashCode => Object.hash(token, user);

  // The token is a secret: keep it out of logs.
  @override
  String toString() => 'AuthResult($user)';
}

/// `data` of `POST /auth/otp/verify` with purpose `reset`: a one-time token
/// for `POST /auth/reset-password`.
class ResetToken {
  const ResetToken({required this.token, required this.expiresIn});

  /// Parses `{reset_token, expires_in}`. Throws [FormatException] when
  /// `reset_token` is missing. A missing `expires_in` is the server's 900 s.
  factory ResetToken.fromJson(Map<String, dynamic> json) {
    final token = readNonEmptyString(json['reset_token']);
    if (token == null) throw const FormatException('Invalid reset token');
    return ResetToken(
      token: token,
      expiresIn: readInt(json['expires_in']) ?? defaultExpiresIn,
    );
  }

  /// The server's lifetime, used only when the response has none.
  static const int defaultExpiresIn = 900;

  final String token;

  /// Seconds until it expires.
  final int expiresIn;

  @override
  bool operator ==(Object other) =>
      other is ResetToken &&
      other.token == token &&
      other.expiresIn == expiresIn;

  @override
  int get hashCode => Object.hash(token, expiresIn);

  @override
  String toString() => 'ResetToken(expiresIn: $expiresIn)';
}

/// `esims` in `/auth/me`: order counts for badges and empty states.
class EsimCounts {
  const EsimCounts({required this.total, required this.awaitingPayment});

  /// Parses `{total, awaiting_payment}`; missing counts are 0.
  factory EsimCounts.fromJson(Map<String, dynamic>? json) => EsimCounts(
    total: readInt(json?['total']) ?? 0,
    awaitingPayment: readInt(json?['awaiting_payment']) ?? 0,
  );

  static const EsimCounts zero = EsimCounts(total: 0, awaitingPayment: 0);

  final int total;
  final int awaitingPayment;

  @override
  bool operator ==(Object other) =>
      other is EsimCounts &&
      other.total == total &&
      other.awaitingPayment == awaitingPayment;

  @override
  int get hashCode => Object.hash(total, awaitingPayment);

  @override
  String toString() => 'EsimCounts($total, awaiting: $awaitingPayment)';
}

/// `data` of `GET /auth/me`.
class Me {
  const Me({
    required this.user,
    required this.esims,
    this.unreadNotifications = 0,
  });

  /// Parses `{user, esims, notifications}`. Throws [FormatException] when
  /// `user` is missing or invalid; missing counts are zero.
  factory Me.fromJson(Map<String, dynamic> json) {
    final user = readMap(json['user']);
    if (user == null) throw const FormatException('Invalid /auth/me');
    return Me(
      user: User.fromJson(user),
      esims: EsimCounts.fromJson(readMap(json['esims'])),
      unreadNotifications:
          readInt(readMap(json['notifications'])?['unread_count']) ?? 0,
    );
  }

  final User user;
  final EsimCounts esims;

  /// `notifications.unread_count`: the user's unread inbox entries
  /// (API.md §4.7, §5.7), for the bell.
  final int unreadNotifications;

  @override
  bool operator ==(Object other) =>
      other is Me &&
      other.user == user &&
      other.esims == esims &&
      other.unreadNotifications == unreadNotifications;

  @override
  int get hashCode => Object.hash(user, esims, unreadNotifications);

  @override
  String toString() => 'Me($user, $esims, unread: $unreadNotifications)';
}
