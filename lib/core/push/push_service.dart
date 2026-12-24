// The phone's side of push notifications (TASKS T-6.3): permission, the FCM
// token, Android channels, the foreground notification and taps.
//
// - [MockPushService]: in memory. Used in mock mode (`USE_MOCK_API=true`,
//   no Firebase at all) and by tests, which drive it.
// - `DevicePushService` (device_push_service.dart): the real phone, with
//   `flutter_local_notifications` for permission, channels, foreground
//   display and local taps, and a [PushMessaging] for FCM.

// The mock keeps its fields private behind public parameter names.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'push_message.dart';

/// The Android channel names, in the app language.
class PushChannelNames {
  const PushChannelNames({
    required this.orders,
    required this.ordersDescription,
    required this.usage,
    required this.usageDescription,
  });

  final String orders;
  final String ordersDescription;
  final String usage;
  final String usageDescription;

  @override
  bool operator ==(Object other) =>
      other is PushChannelNames &&
      other.orders == orders &&
      other.ordersDescription == ordersDescription &&
      other.usage == usage &&
      other.usageDescription == usageDescription;

  @override
  int get hashCode =>
      Object.hash(orders, ordersDescription, usage, usageDescription);
}

abstract class PushService {
  /// Whether notifications are allowed now. Android 12 and below: `true`
  /// unless the user turned them off.
  Future<bool> isAllowed();

  /// Shows the system prompt (`POST_NOTIFICATIONS` on Android 13+, the
  /// notification authorization on iOS). Returns whether they're allowed
  /// afterwards.
  Future<bool> requestPermission();

  /// Creates (or renames) the Android channels and turns FCM on. Called
  /// only while `features.push_notifications` is `true`; again after a
  /// language change.
  Future<void> setUp(PushChannelNames names);

  /// The FCM token, or `null` when there's none (no Firebase yet, or FCM
  /// failed).
  Future<String?> token();

  /// New FCM tokens.
  Stream<String> get tokenRefresh;

  /// Deletes this device's FCM token, so nothing sent to it arrives any
  /// more: at sign-out, whatever the server did with its copy. FCM makes a
  /// new token the next time [token] is asked. Never throws.
  Future<void> deleteToken();

  /// The push whose tap started the app, once; `null` otherwise.
  Future<PushMessage?> initialTap();

  /// Taps while the app is running (background or foreground).
  Stream<PushMessage> get taps;

  /// Pushes that arrive while the app is in the foreground.
  Stream<PushMessage> get foreground;

  /// Shows [message] in the tray while the app is in the foreground: needed
  /// on Android, where FCM doesn't. Does nothing on iOS, which shows it
  /// itself.
  Future<void> showForeground(PushMessage message, PushChannelNames names);

  /// Opens the system notification settings for the app.
  Future<void> openSettings();
}

/// FCM, as [PushService] needs it.
abstract class PushMessaging {
  /// Turns FCM on (auto-init is off in the native config until the flag is
  /// `true`), and on iOS lets it show pushes in the foreground.
  Future<void> enable();

  Future<String?> token();
  Stream<String> get tokenRefresh;

  /// Deletes the FCM token on this device.
  Future<void> deleteToken();
  Future<PushMessage?> initialMessage();
  Stream<PushMessage> get opened;
  Stream<PushMessage> get foreground;
}

/// FCM before the Firebase files are in place (TASKS T-6.1): no token and
/// no messages, so nothing registers, and nothing breaks.
class UnconfiguredPushMessaging implements PushMessaging {
  const UnconfiguredPushMessaging();

  @override
  Future<void> enable() async {}

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefresh => const Stream.empty();

  @override
  Future<void> deleteToken() async {}

  @override
  Future<PushMessage?> initialMessage() async => null;

  @override
  Stream<PushMessage> get opened => const Stream.empty();

  @override
  Stream<PushMessage> get foreground => const Stream.empty();
}

/// An in-memory [PushService]: mock mode and tests.
///
/// Starts not allowed. [requestPermission] answers [grantOnRequest]. Tests
/// call [setAllowed], [emitTap], [emitForeground] and [emitToken], and read
/// [prompts], [setUps], [shown], [deleted] and [settingsOpened].
class MockPushService implements PushService {
  MockPushService({
    bool allowed = false,
    this.grantOnRequest = true,
    String? token = 'mock-fcm-token',
    this.initial,
  }) : _allowed = allowed,
       _token = token;

  bool _allowed;
  String? _token;

  /// What [requestPermission] answers.
  bool grantOnRequest;

  /// What [initialTap] returns, once.
  PushMessage? initial;

  int prompts = 0;
  final List<PushChannelNames> setUps = [];
  final List<PushMessage> shown = [];
  int settingsOpened = 0;

  final _taps = StreamController<PushMessage>.broadcast();
  final _foreground = StreamController<PushMessage>.broadcast();
  final _tokens = StreamController<String>.broadcast();

  /// Changes the permission, as the user would in the phone's settings.
  void setAllowed(bool allowed) => _allowed = allowed;

  void emitTap(PushMessage message) => _taps.add(message);

  void emitForeground(PushMessage message) => _foreground.add(message);

  /// A new FCM token.
  void emitToken(String token) {
    _token = token;
    _tokens.add(token);
  }

  @override
  Future<bool> isAllowed() async => _allowed;

  @override
  Future<bool> requestPermission() async {
    prompts++;
    _allowed = grantOnRequest;
    return _allowed;
  }

  @override
  Future<void> setUp(PushChannelNames names) async => setUps.add(names);

  @override
  Future<String?> token() async => _token;

  @override
  Stream<String> get tokenRefresh => _tokens.stream;

  /// The tokens deleted so far. The next [token] is a new one.
  final List<String?> deleted = [];

  @override
  Future<void> deleteToken() async {
    deleted.add(_token);
    if (_token != null) _token = 'mock-fcm-token-${deleted.length + 1}';
  }

  @override
  Future<PushMessage?> initialTap() async {
    final message = initial;
    initial = null;
    return message;
  }

  @override
  Stream<PushMessage> get taps => _taps.stream;

  @override
  Stream<PushMessage> get foreground => _foreground.stream;

  @override
  Future<void> showForeground(
    PushMessage message,
    PushChannelNames names,
  ) async => shown.add(message);

  @override
  Future<void> openSettings() async => settingsOpened++;
}
