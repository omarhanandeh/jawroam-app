// FCM through `firebase_messaging` (TASKS T-6.1, T-6.3).
//
// Used by `pushServiceProvider` once `main()` has started Firebase
// (firebase_setup.dart).

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_message.dart';
import 'push_service.dart';

class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging({FirebaseMessaging? messaging})
    : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;

  static PushMessage _message(RemoteMessage m) => PushMessage.fromData(
    m.data,
    title: m.notification?.title,
    body: m.notification?.body,
    channelId: m.notification?.android?.channelId,
    tag: m.notification?.android?.tag,
  );

  @override
  Future<void> enable() async {
    // Auto-init is off in the manifest and Info.plist, so no token exists
    // until the flag is on.
    await _messaging.setAutoInitEnabled(true);
    // iOS: show pushes that arrive in the foreground (Android shows them
    // with flutter_local_notifications instead).
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  @override
  Future<String?> token() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          await _messaging.getAPNSToken() == null) {
        // FCM has no token on iOS before the APNs one; the refresh stream
        // brings it.
        return null;
      }
      // The FCM registration token, which the server sends to (API.md §5.5,
      // §6.6). firebase_messaging 17 deprecates it for the opt-in FID
      // registration (`register()` / `onRegistered`), which the backend
      // doesn't use; the token API stays the default and works.
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      // Debug builds only: for "Send test message" in the Firebase console.
      if (kDebugMode) debugPrint('FCM token: $token');
      return token;
    } catch (e) {
      debugPrint('FCM token failed: $e');
      return null;
    }
  }

  @override
  // See [token] on the deprecation.
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => _messaging.onTokenRefresh;

  @override
  // Deletes the registration token [token] returns. See [token] on the
  // deprecation: `unregister()` belongs to the FID registration the backend
  // doesn't use.
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Future<PushMessage?> initialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _message(message);
  }

  @override
  Stream<PushMessage> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_message);

  @override
  Stream<PushMessage> get foreground =>
      FirebaseMessaging.onMessage.map(_message);
}
