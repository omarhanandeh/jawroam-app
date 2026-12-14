// Who is using the app: unknown, a guest, or a signed-in customer
// (API.md §1.6).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';
import '../network/interceptors/session_expiry_interceptor.dart';
import '../storage/secure_storage.dart';

export '../network/interceptors/session_expiry_interceptor.dart'
    show SignedOutReason;

/// The session.
@immutable
sealed class SessionState {
  const SessionState();

  /// The token, or `null` unless signed in.
  String? get token => null;

  /// The user, or `null` unless signed in.
  User? get user => null;

  bool get isSignedIn => false;
}

/// Before the stored session has been read (Splash).
class SessionUnknown extends SessionState {
  const SessionUnknown();

  @override
  bool operator ==(Object other) => other is SessionUnknown;

  @override
  int get hashCode => 0;
}

/// No one is signed in.
///
/// [reason] is set when the server ended the session (so the app can say
/// why), and `null` after a normal sign-out or when there was no session.
class SessionGuest extends SessionState {
  const SessionGuest({this.reason, this.message});

  final SignedOutReason? reason;

  /// The server's localised message, for [SignedOutReason.suspended].
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is SessionGuest &&
      other.reason == reason &&
      other.message == message;

  @override
  int get hashCode => Object.hash(reason, message);

  @override
  String toString() => 'SessionGuest($reason)';
}

/// A customer is signed in.
class SessionSignedIn extends SessionState {
  const SessionSignedIn({required this.token, required this.user});

  @override
  final String token;

  @override
  final User user;

  @override
  bool get isSignedIn => true;

  @override
  bool operator ==(Object other) =>
      other is SessionSignedIn && other.token == token && other.user == user;

  @override
  int get hashCode => Object.hash(token, user);

  @override
  String toString() => 'SessionSignedIn($user)';
}

/// Holds the session and keeps [SessionStore] in step with it.
///
/// Every change applies to the state at once (so the next request uses it),
/// then is saved. Saves run one after another in call order, so the store
/// always ends up matching the latest state.
class SessionNotifier extends Notifier<SessionState> {
  Future<void> _saving = Future.value();

  SessionStore get _store => ref.read(sessionStoreProvider);

  @override
  SessionState build() => const SessionUnknown();

  /// Reads the stored session: signed in with the cached user, or a guest.
  /// Splash calls this once; later calls do nothing.
  Future<void> restore() async {
    if (state is! SessionUnknown) return;
    final stored = await _store.read();
    // A sign-in or sign-out during the read wins over the stored value.
    if (state is! SessionUnknown) return;
    state = stored == null
        ? const SessionGuest()
        : SessionSignedIn(token: stored.token, user: stored.user);
  }

  /// Signs in with the token and user from `/auth/login`,
  /// `/auth/otp/verify` (register) or `/auth/reset-password`.
  Future<void> signIn({required String token, required User user}) {
    state = SessionSignedIn(token: token, user: user);
    return _save((s) => s.write(StoredSession(token: token, user: user)));
  }

  /// Replaces the cached user (from `/auth/me` or `PATCH /profile`).
  /// Does nothing unless signed in.
  Future<void> updateUser(User user) {
    final current = state;
    if (current is! SessionSignedIn) return _saving;
    state = SessionSignedIn(token: current.token, user: user);
    return _save(
      (s) => s.write(StoredSession(token: current.token, user: user)),
    );
  }

  /// Signs out on the user's request. Clears the token and cached user.
  Future<void> signOut() {
    state = const SessionGuest();
    return _save((s) => s.clear());
  }

  /// The server ended the session (401 `unauthenticated` or 403
  /// `account_suspended`). Clears the token and cached user, and keeps
  /// [reason] and [message] for the app to show. Does nothing unless signed
  /// in, so several failing requests end the session once.
  Future<void> expire(SignedOutReason reason, [String? message]) {
    if (state is! SessionSignedIn) return _saving;
    state = SessionGuest(reason: reason, message: message);
    return _save((s) => s.clear());
  }

  Future<void> _save(Future<void> Function(SessionStore store) op) {
    final store = _store;
    return _saving = _saving.then((_) => op(store)).catchError((Object e) {
      // The in-memory session is still right; it's only not saved.
      debugPrint('Session save failed: $e');
    });
  }
}

/// The session. Read the token with `ref.watch(sessionProvider).token`.
final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);
