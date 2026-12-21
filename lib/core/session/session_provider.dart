// Who is using the app: unknown, a guest, or a signed-in customer
// (API.md §1.6).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/domain/auth_result.dart';
import '../models/user.dart';
import '../network/api_exception.dart';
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
///
/// At Splash, [restore] starts signed in with the cached user and checks the
/// token with `GET /auth/me` (API.md §4.7):
///
/// - Success: the cached user is replaced by the server's.
/// - 401 `unauthenticated`: a plain guest, with no error to show.
/// - 403 `account_suspended`: signed out with the server's message.
/// - No network (or any other failure): stays signed in with the cached
///   user, and tries again with [retryDelays] until the server answers.
class SessionNotifier extends Notifier<SessionState> {
  Future<void> _saving = Future.value();
  Timer? _retry;
  int _retries = 0;

  /// While Splash waits in [restore]: a 401 then ends the session quietly.
  bool _restoring = false;

  /// How long Splash waits for `/auth/me` before it goes on with the cached
  /// user. A later answer is still applied.
  static Duration restoreWait = const Duration(seconds: 5);

  /// The waits between `/auth/me` retries after a failure; the last one
  /// repeats.
  static List<Duration> retryDelays = const [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  SessionStore get _store => ref.read(sessionStoreProvider);
  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  SessionState build() {
    ref.onDispose(_cancelRetry);
    return const SessionUnknown();
  }

  /// Reads the stored session and, with a token, checks it with
  /// `/auth/me`. Splash calls this once; later calls do nothing.
  ///
  /// Returns once the check is done, or after [restoreWait].
  Future<void> restore() async {
    if (state is! SessionUnknown) return;
    final stored = await _store.read();
    // A sign-in or sign-out during the read wins over the stored value.
    if (state is! SessionUnknown) return;
    if (stored == null) {
      state = const SessionGuest();
      return;
    }
    // Signed in first, so the check is sent with the token.
    state = SessionSignedIn(token: stored.token, user: stored.user);
    _restoring = true;
    try {
      await _check().timeout(restoreWait);
    } on TimeoutException {
      // Go on with the cached user; the check still finishes.
    } finally {
      _restoring = false;
    }
  }

  /// Checks the token and refreshes the cached user. During [restore], a
  /// 401 ends the session quietly (Splash shows no error for it).
  Future<void> _check() async {
    final current = state;
    if (current is! SessionSignedIn) return;
    _cancelRetry();
    try {
      final me = await _auth.me(quiet: true);
      if (_isCurrent(current)) {
        _retries = 0;
        await updateUser(me.user);
      }
    } on ApiException catch (e) {
      if (!_isCurrent(current)) return;
      switch ((e.statusCode, e.errorCode)) {
        case (401, ApiErrorCode.unauthenticated):
          if (_restoring) {
            state = const SessionGuest();
            await _save((s) => s.clear());
          } else {
            await expire(SignedOutReason.sessionExpired, e.message);
          }
        case (403, ApiErrorCode.accountSuspended):
          await expire(SignedOutReason.suspended, e.message);
        // Asking again can't help: the router shows the update page.
        case (_, ApiErrorCode.updateRequired):
          break;
        default:
          _scheduleRetry();
      }
    } catch (e) {
      if (!_isCurrent(current)) return;
      debugPrint('Session check failed: $e');
      _scheduleRetry();
    }
  }

  bool _isCurrent(SessionSignedIn checked) {
    final now = state;
    return now is SessionSignedIn && now.token == checked.token;
  }

  void _scheduleRetry() {
    final delays = retryDelays;
    final delay = delays[math.min(_retries, delays.length - 1)];
    _retries++;
    _retry = Timer(delay, () {
      _retry = null;
      _check();
    });
  }

  void _cancelRetry() {
    _retry?.cancel();
    _retry = null;
  }

  /// Whether a failed check is waiting to be tried again.
  @visibleForTesting
  bool get retryPending => _retry != null;

  /// Signs in with the token and user from `/auth/login`,
  /// `/auth/otp/verify` (register) or `/auth/reset-password`.
  Future<void> signIn({required String token, required User user}) {
    _cancelRetry();
    _retries = 0;
    state = SessionSignedIn(token: token, user: user);
    return _save((s) => s.write(StoredSession(token: token, user: user)));
  }

  /// [signIn] with an [AuthResult].
  Future<void> signInWith(AuthResult result) =>
      signIn(token: result.token, user: result.user);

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

  final List<Future<void> Function()> _beforeLogout = [];

  /// Adds [hook] to run at the start of [logout], while still signed in
  /// (the push registrar's `DELETE /push-tokens`). A failed or slow hook
  /// never keeps the user signed in. Returns a function that removes it.
  void Function() addBeforeLogout(Future<void> Function() hook) {
    _beforeLogout.add(hook);
    return () => _beforeLogout.remove(hook);
  }

  /// Logs out on the user's request: runs the [addBeforeLogout] hooks
  /// (this device's `DELETE /push-tokens`), deletes the token on the
  /// server (`POST /auth/logout`) when it can, then clears everything with
  /// [signOut]. A failed or slow request doesn't keep the user signed in.
  Future<void> logout() async {
    if (state is SessionSignedIn) {
      // The hooks first, while the token still works: this device's push
      // token (API.md §5.6). The server removes it with the token anyway.
      for (final hook in List.of(_beforeLogout)) {
        try {
          await hook().timeout(restoreWait);
        } catch (e) {
          debugPrint('Before-logout step failed: $e');
        }
      }
      try {
        await _auth.logout().timeout(restoreWait);
      } catch (e) {
        debugPrint('Logout request failed: $e');
      }
    }
    await signOut();
  }

  /// Clears the token and cached user on this device only.
  Future<void> signOut() {
    _cancelRetry();
    state = const SessionGuest();
    return _save((s) => s.clear());
  }

  /// The server ended the session (401 `unauthenticated` or 403
  /// `account_suspended`). Clears the token and cached user, and keeps
  /// [reason] and [message] for the app to show. Does nothing unless signed
  /// in, so several failing requests end the session once.
  Future<void> expire(SignedOutReason reason, [String? message]) {
    if (state is! SessionSignedIn) return _saving;
    _cancelRetry();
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
