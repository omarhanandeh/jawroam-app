// Login (10): `POST /auth/login` (API.md §4.4) and the errors the page shows.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/keep_alive.dart';
import '../data/auth_repository.dart';
import '../domain/otp.dart';

/// Why the last login attempt failed, as the page shows it.
@immutable
sealed class LoginError {
  const LoginError();
}

/// 401 `invalid_credentials`: an inline error under the password.
class LoginInvalidCredentials extends LoginError {
  const LoginInvalidCredentials();

  @override
  bool operator ==(Object other) => other is LoginInvalidCredentials;

  @override
  int get hashCode => 1;
}

/// 404 `account_not_found`: the server's [message] with a "Create account"
/// button. Over the server's limits it's `invalid_credentials` instead.
class LoginAccountNotFound extends LoginError {
  const LoginAccountNotFound(this.message);

  /// `null` when the server sent none; the page shows its own text.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is LoginAccountNotFound && other.message == message;

  @override
  int get hashCode => message.hashCode;
}

/// 429 `too_many_attempts`: locked for [minutes] (from `data.retry_after`).
class LoginLocked extends LoginError {
  const LoginLocked(this.minutes);

  /// The default lockout (API.md §4.4: 15 minutes) when the server sends no
  /// `retry_after`.
  static const int defaultMinutes = 15;

  /// Whole minutes, rounded up, at least 1.
  final int minutes;

  /// [retryAfter] seconds as whole minutes, rounded up.
  static int minutesFor(int? retryAfter) {
    if (retryAfter == null || retryAfter <= 0) return defaultMinutes;
    return (retryAfter / 60).ceil();
  }

  @override
  bool operator ==(Object other) =>
      other is LoginLocked && other.minutes == minutes;

  @override
  int get hashCode => minutes.hashCode;
}

/// 403 `account_suspended`: the server's [message] with WhatsApp support.
/// No token is stored.
class LoginSuspended extends LoginError {
  const LoginSuspended(this.message);

  /// `null` when the server sent none; the page shows its own text.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is LoginSuspended && other.message == message;

  @override
  int get hashCode => message.hashCode;
}

/// Any other failure: 422 field errors ([exception] holds `errors`),
/// offline, rate limits, server errors.
class LoginFailed extends LoginError {
  const LoginFailed(this.exception);

  final ApiException exception;

  bool get isOffline => exception.errorCode == ApiErrorCode.networkError;

  @override
  bool operator ==(Object other) =>
      other is LoginFailed && other.exception.errorCode == exception.errorCode;

  @override
  int get hashCode => exception.errorCode.hashCode;
}

/// The login form's state.
@immutable
class LoginState {
  const LoginState({this.submitting = false, this.error});

  final bool submitting;
  final LoginError? error;

  @override
  bool operator ==(Object other) =>
      other is LoginState &&
      other.submitting == submitting &&
      other.error == error;

  @override
  int get hashCode => Object.hash(submitting, error);

  @override
  String toString() => 'LoginState(submitting: $submitting, error: $error)';
}

/// Sends the login and signs in. The router then leaves the auth screens for
/// `from` (or the Store), so success needs nothing else here.
class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  /// Logs in with [phone] (E.164) and [password]. Returns whether it
  /// signed in. Does nothing while a login is in flight.
  ///
  /// The controller stays alive until the answer is in, so a token the
  /// server issued is always kept, even if the page is gone.
  Future<bool> submit({required String phone, required String password}) =>
      ref.keepAliveDuring(() => _submit(phone: phone, password: password));

  Future<bool> _submit({
    required String phone,
    required String password,
  }) async {
    if (state.submitting) return false;
    state = const LoginState(submitting: true);
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .login(phone: phone, password: password);
      await ref.read(sessionProvider.notifier).signInWith(result);
      if (ref.mounted) state = const LoginState();
      return true;
    } on ApiException catch (e) {
      if (ref.mounted) state = LoginState(error: errorFor(e));
      return false;
    }
  }

  /// Clears the error, for example when the user edits a field.
  void clearError() {
    if (state.error != null && !state.submitting) {
      state = const LoginState();
    }
  }

  /// The page's error for [e].
  static LoginError errorFor(ApiException e) => switch (e.errorCode) {
    AuthErrorCode.invalidCredentials => const LoginInvalidCredentials(),
    AuthErrorCode.accountNotFound => LoginAccountNotFound(e.message),
    AuthErrorCode.tooManyAttempts => LoginLocked(
      LoginLocked.minutesFor(e.retryAfter),
    ),
    ApiErrorCode.accountSuspended => LoginSuspended(e.message),
    _ => LoginFailed(e),
  };
}

/// The login form. Disposed with the page, so a new visit starts clean.
final loginControllerProvider =
    NotifierProvider.autoDispose<LoginController, LoginState>(
      LoginController.new,
    );
