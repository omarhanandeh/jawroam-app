// Signs the user out when the server ends the session (API.md §1.6, §1.7).

import 'package:dio/dio.dart';

import '../api_exception.dart';
import 'api_error_interceptor.dart';
import 'auth_token_interceptor.dart';

/// Why the server ended the session.
enum SignedOutReason {
  /// 401 `unauthenticated`: the token is unknown or was revoked.
  sessionExpired,

  /// 403 `account_suspended`.
  suspended,
}

/// Called when the server ends the session. [message] is the server's
/// localised text, or `null` when it sent none.
typedef OnSignedOut = void Function(SignedOutReason reason, String? message);

/// Calls [onSignedOut] on `401 unauthenticated` or `403 account_suspended`.
///
/// Only when the request was sent with the **current** token: a login that
/// fails with `account_suspended` (no token yet) is left to the login screen,
/// and a late answer to a request made with an older token doesn't sign out
/// a session that has since started. The error still reaches the caller.
class SessionExpiryInterceptor extends Interceptor {
  SessionExpiryInterceptor({required this.token, required this.onSignedOut});

  /// Set `extra[skipKey] = true` on a request whose caller handles these
  /// errors itself (the session check at Splash).
  static const String skipKey = 'skip_session_expiry';

  /// The current token, or `null` for a guest.
  final String? Function() token;

  final OnSignedOut onSignedOut;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final reason = _reason(err.apiException);
    if (reason != null &&
        err.requestOptions.extra[skipKey] != true &&
        _sentWithCurrentToken(err.requestOptions)) {
      onSignedOut(reason, err.apiException.message);
    }
    handler.next(err);
  }

  static SignedOutReason? _reason(ApiException e) {
    return switch ((e.statusCode, e.errorCode)) {
      (401, ApiErrorCode.unauthenticated) => SignedOutReason.sessionExpired,
      (403, ApiErrorCode.accountSuspended) => SignedOutReason.suspended,
      _ => null,
    };
  }

  bool _sentWithCurrentToken(RequestOptions options) {
    final current = token();
    if (current == null || current.isEmpty) return false;
    return options.headers['Authorization'] ==
        AuthTokenInterceptor.bearer(current);
  }
}
