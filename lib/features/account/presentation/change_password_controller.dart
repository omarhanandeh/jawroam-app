// Change password (11.4): `PUT /profile/password` (API.md §5.2). The
// current token stays valid, so the user stays signed in.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/domain/otp.dart' show AuthErrorCode;
import '../../auth/presentation/login_controller.dart' show LoginLocked;
import '../data/account_repository.dart';
import '../domain/open_order.dart' show AccountErrorCode;

/// Why the last change failed.
@immutable
sealed class ChangePasswordError {
  const ChangePasswordError();
}

/// 403 `wrong_password`, or a 422 on `current_password`: shown on the
/// current-password field. [message] is the server's field message.
class ChangeWrongPassword extends ChangePasswordError {
  const ChangeWrongPassword([this.message]);

  final String? message;
}

/// 422 `password_unchanged`: shown on the new-password field.
class ChangeUnchanged extends ChangePasswordError {
  const ChangeUnchanged();
}

/// 429 `too_many_attempts`: locked for [minutes].
class ChangeLocked extends ChangePasswordError {
  const ChangeLocked(this.minutes);

  final int minutes;
}

/// 422 field errors on `password` / `password_confirmation`.
class ChangeFieldErrors extends ChangePasswordError {
  const ChangeFieldErrors({this.password, this.confirmation});

  final String? password;
  final String? confirmation;
}

/// Anything else. [message] is the server's, when it sent one.
class ChangeFailed extends ChangePasswordError {
  const ChangeFailed({this.message, this.offline = false});

  final String? message;
  final bool offline;
}

@immutable
class ChangePasswordState {
  const ChangePasswordState({
    this.saving = false,
    this.error,
    this.done = false,
  });

  final bool saving;
  final ChangePasswordError? error;

  /// The server changed the password.
  final bool done;
}

class ChangePasswordController extends Notifier<ChangePasswordState> {
  @override
  ChangePasswordState build() => const ChangePasswordState();

  /// Forgets the last error (the user changed a field).
  void clearError() {
    if (state.error != null && !state.saving) {
      state = const ChangePasswordState();
    }
  }

  /// Sends the change. Does nothing while one is in flight or after it's
  /// done.
  Future<void> submit({
    required String currentPassword,
    required String password,
  }) async {
    if (state.saving || state.done) return;
    state = const ChangePasswordState(saving: true);
    try {
      await ref
          .read(accountRepositoryProvider)
          .changePassword(currentPassword: currentPassword, password: password);
      if (!ref.mounted) return;
      state = const ChangePasswordState(done: true);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = ChangePasswordState(error: _errorFor(e));
    } catch (e) {
      debugPrint('Change password failed: $e');
      if (!ref.mounted) return;
      state = const ChangePasswordState(error: ChangeFailed());
    }
  }

  static ChangePasswordError _errorFor(ApiException e) {
    switch (e.errorCode) {
      case AccountErrorCode.wrongPassword:
        return const ChangeWrongPassword();
      case AccountErrorCode.passwordUnchanged:
        return const ChangeUnchanged();
      case AuthErrorCode.tooManyAttempts:
        return ChangeLocked(LoginLocked.minutesFor(e.retryAfter));
      case ApiErrorCode.validationFailed:
        final current = e.fieldError('current_password');
        if (current != null) return ChangeWrongPassword(current);
        final password = e.fieldError('password');
        final confirmation = e.fieldError('password_confirmation');
        if (password != null || confirmation != null) {
          return ChangeFieldErrors(
            password: password,
            confirmation: confirmation,
          );
        }
        return ChangeFailed(message: e.message);
      case ApiErrorCode.networkError:
        return const ChangeFailed(offline: true);
      default:
        return ChangeFailed(message: e.message);
    }
  }
}

final changePasswordControllerProvider =
    NotifierProvider.autoDispose<ChangePasswordController, ChangePasswordState>(
      ChangePasswordController.new,
    );
