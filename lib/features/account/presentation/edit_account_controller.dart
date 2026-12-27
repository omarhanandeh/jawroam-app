// Edit account (11.2): `PATCH /profile` (API.md §5.1).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/keep_alive.dart';
import '../../auth/domain/otp.dart' show AuthErrorCode;
import '../../auth/presentation/login_controller.dart' show LoginLocked;
import '../data/account_repository.dart';
import '../domain/open_order.dart' show AccountErrorCode;

/// Why the last save failed.
@immutable
sealed class EditAccountError {
  const EditAccountError();
}

/// 403 `wrong_password`, or a 422 on `current_password`: shown in the
/// password dialog. [message] is the server's field message, if any.
class EditWrongPassword extends EditAccountError {
  const EditWrongPassword([this.message]);

  final String? message;
}

/// 429 `too_many_attempts`: locked for [minutes].
class EditLocked extends EditAccountError {
  const EditLocked(this.minutes);

  final int minutes;
}

/// 409 `email_taken`, or 422 field errors on `name` / `email`: shown on
/// the fields. A `null` message on [email] with [emailTaken] uses the
/// app's "taken" text.
class EditFieldErrors extends EditAccountError {
  const EditFieldErrors({this.name, this.email, this.emailTaken = false});

  final String? name;
  final String? email;
  final bool emailTaken;
}

/// Anything else. [message] is the server's, when it sent one.
class EditFailed extends EditAccountError {
  const EditFailed({this.message, this.offline = false});

  final String? message;
  final bool offline;
}

@immutable
class EditAccountState {
  const EditAccountState({this.saving = false, this.error, this.saved = false});

  final bool saving;
  final EditAccountError? error;

  /// The server saved the changes, and the session user was updated.
  final bool saved;

  /// Whether [error] belongs in the password dialog.
  bool get passwordError => error is EditWrongPassword || error is EditLocked;
}

class EditAccountController extends Notifier<EditAccountState> {
  @override
  EditAccountState build() => const EditAccountState();

  /// Forgets the last error (the user changed something).
  void clearError() {
    if (state.error != null && !state.saving) {
      state = const EditAccountState();
    }
  }

  /// Sends the fields that changed: [name] and [email] are `null` when
  /// they didn't, and a blank [email] removes it. [currentPassword] is required by the server when [email]
  /// is sent. On success the session user and its cached copy are
  /// replaced. Does nothing while a save is in flight.
  ///
  /// The controller stays alive until the answer is in, so a saved change
  /// always reaches the session user, even if the page is gone.
  Future<void> save({String? name, String? email, String? currentPassword}) =>
      ref.keepAliveDuring(
        () => _save(name: name, email: email, currentPassword: currentPassword),
      );

  Future<void> _save({
    String? name,
    String? email,
    String? currentPassword,
  }) async {
    if (state.saving) return;
    state = const EditAccountState(saving: true);
    try {
      final user = await ref
          .read(accountRepositoryProvider)
          .updateProfile(
            name: name,
            email: email,
            currentPassword: email == null ? null : currentPassword,
          );
      await ref.read(sessionProvider.notifier).updateUser(user);
      if (!ref.mounted) return;
      state = const EditAccountState(saved: true);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = EditAccountState(error: _errorFor(e));
    } catch (e) {
      debugPrint('Edit account failed: $e');
      if (!ref.mounted) return;
      state = const EditAccountState(error: EditFailed());
    }
  }

  static EditAccountError _errorFor(ApiException e) {
    switch (e.errorCode) {
      case AccountErrorCode.wrongPassword:
        return const EditWrongPassword();
      case AuthErrorCode.tooManyAttempts:
        return EditLocked(LoginLocked.minutesFor(e.retryAfter));
      case AuthErrorCode.emailTaken:
        return const EditFieldErrors(emailTaken: true);
      case ApiErrorCode.validationFailed:
        final password = e.fieldError('current_password');
        if (password != null) return EditWrongPassword(password);
        final name = e.fieldError('name');
        final email = e.fieldError('email');
        if (name != null || email != null) {
          return EditFieldErrors(name: name, email: email);
        }
        return EditFailed(message: e.message);
      case ApiErrorCode.networkError:
        return const EditFailed(offline: true);
      default:
        return EditFailed(message: e.message);
    }
  }
}

final editAccountControllerProvider =
    NotifierProvider.autoDispose<EditAccountController, EditAccountState>(
      EditAccountController.new,
    );
