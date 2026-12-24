// The real phone's [PushService] (TASKS T-6.3, T-6.4).
//
// `flutter_local_notifications` does what needs no Firebase: the
// permission (including `POST_NOTIFICATIONS` on Android 13+), the Android
// channels, the tray notification while the app is in the foreground
// (Android only: FCM doesn't show one then) and taps on it. FCM itself
// (token, pushes, taps on pushes) comes from a [PushMessaging].

import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'push_message.dart';
import 'push_service.dart';

class DevicePushService implements PushService {
  DevicePushService(this._messaging, {FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final PushMessaging _messaging;

  /// The FCM side, for tests.
  @visibleForTesting
  PushMessaging get messaging => _messaging;
  final FlutterLocalNotificationsPlugin _plugin;
  final _localTaps = StreamController<PushMessage>.broadcast();
  Future<void>? _initialized;

  /// The status bar icon: a white silhouette of the brand symbol at every
  /// density (tool/gen_brand_images.py). The manifest makes it FCM's
  /// default too.
  static const String androidIcon = '@drawable/ic_stat_notification';

  /// The icon's accent colour, brand teal `#14A3A8` like the manifest's
  /// `default_notification_color`.
  static const Color androidColor = Color(0xFF14A3A8);

  bool get _android => defaultTargetPlatform == TargetPlatform.android;
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _iosPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Initialises the plugin once. Never asks for permission: that's only
  /// [requestPermission], after the explanation sheet (T-6.5).
  Future<void> _init() => _initialized ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(androidIcon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final message = PushMessage.fromPayload(response.payload);
          if (message != null) _localTaps.add(message);
        },
      )
      .then((_) {});

  @override
  Future<bool> isAllowed() async {
    try {
      await _init();
      if (_android) {
        return await _androidPlugin?.areNotificationsEnabled() ?? false;
      }
      if (_ios) {
        return (await _iosPlugin?.checkPermissions())?.isEnabled ?? false;
      }
    } catch (e) {
      debugPrint('Push permission check failed: $e');
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await _init();
      if (_android) {
        await _androidPlugin?.requestNotificationsPermission();
      } else if (_ios) {
        await _iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (e) {
      debugPrint('Push permission request failed: $e');
    }
    return isAllowed();
  }

  @override
  Future<void> setUp(PushChannelNames names) async {
    try {
      await _init();
      final android = _androidPlugin;
      if (_android && android != null) {
        for (final channel in _channels(names)) {
          // Creating a channel again with the same id renames it.
          await android.createNotificationChannel(channel);
        }
      }
      await _messaging.enable();
    } catch (e) {
      debugPrint('Push set-up failed: $e');
    }
  }

  static List<AndroidNotificationChannel> _channels(PushChannelNames names) => [
    AndroidNotificationChannel(
      PushChannel.orders.id,
      names.orders,
      description: names.ordersDescription,
      importance: Importance.high,
    ),
    AndroidNotificationChannel(
      PushChannel.usage.id,
      names.usage,
      description: names.usageDescription,
      importance: Importance.defaultImportance,
    ),
  ];

  @override
  Future<String?> token() => _messaging.token();

  @override
  Stream<String> get tokenRefresh => _messaging.tokenRefresh;

  @override
  Future<void> deleteToken() async {
    try {
      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('Push token delete failed: $e');
    }
  }

  @override
  Future<PushMessage?> initialTap() async {
    try {
      final fromPush = await _messaging.initialMessage();
      if (fromPush != null) return fromPush;
      await _init();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        return PushMessage.fromPayload(launch!.notificationResponse?.payload);
      }
    } catch (e) {
      debugPrint('Push initial tap failed: $e');
    }
    return null;
  }

  @override
  Stream<PushMessage> get taps {
    late final StreamController<PushMessage> merged;
    final subscriptions = <StreamSubscription<PushMessage>>[];
    merged = StreamController<PushMessage>.broadcast(
      onListen: () {
        subscriptions
          ..add(_messaging.opened.listen(merged.add))
          ..add(_localTaps.stream.listen(merged.add));
      },
      onCancel: () {
        for (final s in subscriptions) {
          s.cancel();
        }
        subscriptions.clear();
      },
    );
    return merged.stream;
  }

  @override
  Stream<PushMessage> get foreground => _messaging.foreground;

  @override
  Future<void> showForeground(
    PushMessage message,
    PushChannelNames names,
  ) async {
    // iOS shows foreground pushes itself (FirebasePushMessaging.enable).
    if (!_android) return;
    try {
      await _init();
      final orders = message.channel == PushChannel.orders;
      await _plugin.show(
        id: message.orderId ?? message.hashCode & 0x7fffffff,
        title: message.title,
        body: message.body,
        payload: message.toPayload(),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            message.channel.id,
            orders ? names.orders : names.usage,
            channelDescription: orders
                ? names.ordersDescription
                : names.usageDescription,
            importance: orders ? Importance.high : Importance.defaultImportance,
            priority: orders ? Priority.high : Priority.defaultPriority,
            tag: message.tag,
            icon: androidIcon,
            color: androidColor,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Foreground push display failed: $e');
    }
  }

  @override
  Future<void> openSettings() =>
      AppSettings.openAppSettings(type: AppSettingsType.notification);
}
