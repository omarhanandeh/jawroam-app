// When this device's push token is sent to the server or removed
// (API.md §5.5, §5.6; TASKS T-6.6).
//
// Registers (`POST /push-tokens`) while `features.push_notifications` is
// `true`, the user is signed in and notifications are allowed:
// - at sign-in (login, sign-up, a reset that signs in: all
//   `SessionNotifier.signIn`) and at session restore, so on every launch,
//   which also covers app updates and a token the server dropped as invalid;
// - when FCM gives a new token;
// - when the language changes;
// - when permission becomes allowed (after the prompt, or on resume).
// The same registration isn't sent twice in one run.
//
// Removes (`DELETE /push-tokens`) before `POST /auth/logout`
// ([beforeLogout]), and when the app finds notifications turned off after
// it registered. Nothing on 401, suspension or account deletion: the server
// already removed it with the mobile token.
//
// Whenever the session ends (logout, 401, suspension, account deletion),
// the FCM token is also deleted **on the device** ([forget]). The server
// calls above are best effort: logging out offline leaves the server with
// a token it would keep sending the previous account's pushes to, and a
// deleted token receives nothing. The next sign-in registers a new one.
//
// Failures are logged and tried again at the next trigger; they never show.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/notifications/data/push_tokens_repository.dart';
import '../config/app_config_provider.dart';
import '../locale/locale_provider.dart';
import '../network/dio_provider.dart';
import '../session/session_provider.dart';
import 'push_permission.dart';
import 'push_service_provider.dart';

class PushRegistrar {
  PushRegistrar(this._ref);

  final Ref _ref;
  Future<void> _queue = Future.value();

  /// The session token and registration last sent, so a trigger that
  /// changes nothing sends nothing.
  String? _sentKey;

  /// Whether this run registered (and hasn't removed since).
  bool get registered => _sentKey != null;

  bool get _enabled =>
      _ref.read(remoteAppConfigProvider).features.pushNotifications;

  /// Registers or removes, as the current state asks.
  Future<void> sync() => _run(_sync);

  /// `DELETE /push-tokens` before logout, while the token still works.
  Future<void> beforeLogout() => _run(() async {
    if (!_enabled || _ref.read(sessionProvider) is! SessionSignedIn) return;
    await _remove();
  });

  /// The session ended: deletes the FCM token on this device, whatever
  /// the server did, so a guest never gets the previous account's pushes.
  Future<void> forget() => _run(() async {
    _sentKey = null;
    await _ref.read(pushServiceProvider).deleteToken();
  });

  Future<void> _run(Future<void> Function() step) {
    final next = _queue.then((_) => step());
    _queue = next.catchError((Object e) => debugPrint('Push token: $e'));
    return _queue;
  }

  Future<void> _sync() async {
    final session = _ref.read(sessionProvider);
    if (!_enabled || session is! SessionSignedIn) return;
    final allowed = _ref.read(pushPermissionProvider).allowed;
    if (allowed == false) {
      if (registered) await _remove();
      return;
    }
    if (allowed != true) return;

    final token = await _ref.read(pushServiceProvider).token();
    if (token == null || token.isEmpty) return;
    final client = _ref.read(clientInfoProvider);
    final registration = PushTokenRegistration(
      token: token,
      platform: client.platform,
      locale: _ref.read(localeProvider).languageCode,
      appVersion: client.appVersion,
    );
    final key = [
      session.token,
      registration.token,
      registration.platform,
      registration.locale,
      registration.appVersion,
    ].join('|');
    if (key == _sentKey) return;
    // The session may have ended while the token was read.
    if (_ref.read(sessionProvider).token != session.token) return;
    try {
      await _ref.read(pushTokensRepositoryProvider).register(registration);
      _sentKey = key;
    } catch (e) {
      debugPrint('Push token register failed: $e');
    }
  }

  Future<void> _remove() async {
    try {
      await _ref.read(pushTokensRepositoryProvider).remove();
    } catch (e) {
      debugPrint('Push token remove failed: $e');
    } finally {
      _sentKey = null;
    }
  }
}

/// The app's [PushRegistrar], with its triggers. `PushController` reads it
/// at start-up.
final pushRegistrarProvider = Provider<PushRegistrar>((ref) {
  final registrar = PushRegistrar(ref);
  ref.listen(
    remoteAppConfigProvider.select((c) => c.features.pushNotifications),
    (_, _) => registrar.sync(),
  );
  ref.listen(sessionProvider, (previous, next) {
    if (next is SessionSignedIn && previous?.token != next.token) {
      registrar.sync();
    } else if (previous is SessionSignedIn && next is! SessionSignedIn) {
      registrar.forget();
    }
  });
  ref.listen(localeProvider, (_, _) => registrar.sync());
  ref.listen(
    pushPermissionProvider.select((s) => s.allowed),
    (_, _) => registrar.sync(),
  );
  final refresh = ref
      .read(pushServiceProvider)
      .tokenRefresh
      .listen((_) => registrar.sync());
  ref.onDispose(refresh.cancel);
  ref.onDispose(
    ref.read(sessionProvider.notifier).addBeforeLogout(registrar.beforeLogout),
  );
  return registrar;
});
