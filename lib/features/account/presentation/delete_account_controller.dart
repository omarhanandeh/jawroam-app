// Delete account (11): `POST /account/delete` with the current password
// (API.md §5.4).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/keep_alive.dart';
import '../../auth/domain/otp.dart' show AuthErrorCode;
import '../../auth/presentation/login_controller.dart' show LoginLocked;
import '../data/account_repository.dart';
import '../domain/open_order.dart';

/// Why the last attempt failed.
@immutable
sealed class DeleteAccountError {
  const DeleteAccountError();
}

/// 403 `wrong_password`: shown on the password field.
class DeleteWrongPassword extends DeleteAccountError {
  const DeleteWrongPassword();
}

/// 429 `too_many_attempts`: locked for [minutes].
class DeleteLocked extends DeleteAccountError {
  const DeleteLocked(this.minutes);

  final int minutes;
}

/// 409 `account_has_open_orders`: the server's [message] and the [orders]
/// to finish first.
class DeleteHasOpenOrders extends DeleteAccountError {
  const DeleteHasOpenOrders({required this.message, required this.orders});

  /// `null` when the server sent none; the dialog shows its own text.
  final String? message;
  final List<OpenOrder> orders;
}

/// Anything else (offline, server error…). [message] is the server's, when
/// it sent one.
class DeleteFailed extends DeleteAccountError {
  const DeleteFailed({this.message, this.offline = false});

  final String? message;
  final bool offline;
}

@immutable
class DeleteAccountState {
  const DeleteAccountState({
    this.submitting = false,
    this.error,
    this.deleted = false,
  });

  final bool submitting;
  final DeleteAccountError? error;

  /// The account is gone and the session cleared.
  final bool deleted;
}

class DeleteAccountController extends Notifier<DeleteAccountState> {
  @override
  DeleteAccountState build() => const DeleteAccountState();

  /// Clears the last error, for example once the password changes.
  void clearError() {
    if (state.error != null && !state.submitting) {
      state = const DeleteAccountState();
    }
  }

  /// Deletes the account with [password]. On success the session is
  /// cleared on this device (the server already deleted every token, so
  /// there's no logout call). Does nothing while a request is in flight.
  ///
  /// The controller stays alive until the answer is in, so a deleted
  /// account is always signed out here.
  Future<void> submit(String password) =>
      ref.keepAliveDuring(() => _submit(password));

  Future<void> _submit(String password) async {
    if (state.submitting || state.deleted) return;
    state = const DeleteAccountState(submitting: true);
    try {
      await ref
          .read(accountRepositoryProvider)
          .deleteAccount(currentPassword: password);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = DeleteAccountState(error: _errorFor(e));
      return;
    } catch (e) {
      debugPrint('Delete account failed: $e');
      if (!ref.mounted) return;
      state = const DeleteAccountState(error: DeleteFailed());
      return;
    }
    await ref.read(sessionProvider.notifier).signOut();
    if (!ref.mounted) return;
    state = const DeleteAccountState(deleted: true);
  }

  static DeleteAccountError _errorFor(ApiException e) => switch (e.errorCode) {
    AccountErrorCode.wrongPassword => const DeleteWrongPassword(),
    AuthErrorCode.tooManyAttempts => DeleteLocked(
      LoginLocked.minutesFor(e.retryAfter),
    ),
    AccountErrorCode.accountHasOpenOrders => DeleteHasOpenOrders(
      message: e.message,
      orders: e.openOrders,
    ),
    ApiErrorCode.networkError => const DeleteFailed(offline: true),
    _ => DeleteFailed(message: e.message),
  };
}

/// One attempt's state; reset each time the dialog opens.
final deleteAccountControllerProvider =
    NotifierProvider.autoDispose<DeleteAccountController, DeleteAccountState>(
      DeleteAccountController.new,
    );
