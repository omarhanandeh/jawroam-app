// Saving the new password on 10.3 (`POST /auth/reset-password`, API.md
// §4.5). The server answers with a token, so the user is signed in at once
// and the router leaves the auth screens for `from` (or the Store).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/keep_alive.dart';
import '../data/auth_repository.dart';
import '../domain/otp.dart';
import 'verify_otp_controller.dart';

/// What [ResetPasswordController.submit] did.
sealed class ResetOutcome {
  const ResetOutcome();
}

/// Saved; the user is signed in.
class ResetSignedIn extends ResetOutcome {
  const ResetSignedIn();
}

/// No reset token in memory, or the server refused it
/// (`invalid_reset_token`: wrong, used or older than 15 minutes). The user
/// asks for a new code on 10.2.
class ResetTokenGone extends ResetOutcome {
  const ResetTokenGone();
}

/// Not saved: the error, if any, is in the state.
class ResetNotDone extends ResetOutcome {
  const ResetNotDone();
}

/// The 10.3 form's state.
@immutable
class ResetPasswordState {
  const ResetPasswordState({this.submitting = false, this.failure});

  final bool submitting;

  /// The last error: a `validation_failed` (its `password` message goes on
  /// the field) or anything else (a notice at the top of the card).
  final ApiException? failure;

  @override
  bool operator ==(Object other) =>
      other is ResetPasswordState &&
      other.submitting == submitting &&
      other.failure == failure;

  @override
  int get hashCode => Object.hash(submitting, failure);
}

class ResetPasswordController extends Notifier<ResetPasswordState> {
  @override
  ResetPasswordState build() => const ResetPasswordState();

  /// Saves [password] with the [PasswordReset] kept by 10.1.2, then signs
  /// in. [onSaved] runs once the server accepted it, just before signing in
  /// (which leaves this page), for the page's "saved" toast.
  ///
  /// The controller stays alive until the answer is in: once the server
  /// changed the password (and ended every other session), the user is
  /// signed in here even if the page is gone.
  Future<ResetOutcome> submit(String password, {VoidCallback? onSaved}) =>
      ref.keepAliveDuring(() => _submit(password, onSaved));

  Future<ResetOutcome> _submit(String password, VoidCallback? onSaved) async {
    final reset = ref.read(passwordResetProvider);
    if (reset == null) return const ResetTokenGone();
    if (state.submitting) return const ResetNotDone();
    state = const ResetPasswordState(submitting: true);
    try {
      final auth = await ref
          .read(authRepositoryProvider)
          .resetPassword(
            phone: reset.phone,
            resetToken: reset.token.token,
            password: password,
          );
      // The token is spent: drop it before anything else.
      ref.read(passwordResetProvider.notifier).clear();
      onSaved?.call();
      await ref.read(sessionProvider.notifier).signInWith(auth);
      if (ref.mounted) state = const ResetPasswordState();
      return const ResetSignedIn();
    } on ApiException catch (e) {
      if (!ref.mounted) return const ResetNotDone();
      if (e.errorCode == AuthErrorCode.invalidResetToken) {
        ref.read(passwordResetProvider.notifier).clear();
        state = const ResetPasswordState();
        return const ResetTokenGone();
      }
      state = ResetPasswordState(failure: e);
      return const ResetNotDone();
    }
  }

  /// Clears the error, for example when the user edits a field.
  void clearError() {
    if (state.failure != null && !state.submitting) {
      state = const ResetPasswordState();
    }
  }
}

/// The 10.3 form. Disposed with the page.
final resetPasswordControllerProvider =
    NotifierProvider.autoDispose<ResetPasswordController, ResetPasswordState>(
      ResetPasswordController.new,
    );
