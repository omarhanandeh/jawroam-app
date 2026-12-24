// The server's app configuration, loaded at Splash (PLAN §0.1).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/splash/data/app_config_repository.dart';
import '../locale/locale_provider.dart';
import 'remote_app_config.dart';

export 'remote_app_config.dart';

/// Holds the [RemoteAppConfig]: [RemoteAppConfig.defaults] until a load
/// succeeds, so the app always has a usable config.
///
/// - Splash calls [loadForSplash], which waits at most [splashWait]: on a
///   slow or dead connection the app opens with the defaults instead of
///   sitting on Splash.
/// - Until a load has succeeded, it's tried again in the background
///   ([retryDelays]) and whenever the app comes back to the foreground.
///   Without this, one failed request at start-up left the app without
///   WhatsApp support, legal links, push and the inbox until it was killed.
/// - A late answer is applied like any other: the router and the pages
///   that read the flags and links update, and the router checks the
///   minimum version again.
///
/// The router, checkout and Profile read the feature flags from here; no
/// other code reads them.
///
/// (The build-time `appConfigProvider` in `app_config.dart` is a different
/// thing: `API_BASE_URL` and the mock flag.)
class RemoteAppConfigNotifier extends Notifier<RemoteAppConfig> {
  bool _started = false;
  bool _loaded = false;
  Future<RemoteAppConfig>? _loading;
  bool _reloadAfter = false;
  Timer? _retry;
  int _retries = 0;
  AppLifecycleListener? _lifecycle;

  /// How long Splash waits for `/app-config` before going on with the
  /// defaults. A later answer is still applied.
  static Duration splashWait = const Duration(seconds: 5);

  /// The waits between background tries after a failure, until the first
  /// success; the last one repeats.
  static List<Duration> retryDelays = const [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  /// Whether a load has succeeded in this run.
  bool get loaded => _loaded;

  /// Whether a failed load is waiting to be tried again.
  @visibleForTesting
  bool get retryPending => _retry != null;

  @override
  RemoteAppConfig build() {
    // The links come in the request's language: reload them after a
    // language switch, once Splash has asked for the config.
    ref.listen(localeProvider, (previous, next) {
      if (_started && previous != next) load();
    });
    ref.onDispose(() {
      _retry?.cancel();
      _lifecycle?.dispose();
    });
    return RemoteAppConfig.defaults;
  }

  /// Fetches `/app-config`. On failure keeps the current config (the
  /// defaults, or the last one loaded), still completes normally, and,
  /// while nothing has loaded yet, schedules another try. Returns the
  /// config in use afterwards.
  ///
  /// One request at a time: a call during a load returns that load, and
  /// asks for one more after it (the language may have changed meanwhile).
  Future<RemoteAppConfig> load() {
    _started = true;
    final running = _loading;
    if (running != null) {
      _reloadAfter = true;
      return running;
    }
    _retry?.cancel();
    _retry = null;
    return _loading = _load().whenComplete(() {
      _loading = null;
      if (_reloadAfter && ref.mounted) {
        _reloadAfter = false;
        load();
      }
    });
  }

  /// [load], waiting at most [splashWait]: after that it returns the config
  /// in use (the defaults at start-up) while the request goes on.
  Future<RemoteAppConfig> loadForSplash() async {
    try {
      return await load().timeout(splashWait);
    } on TimeoutException {
      return state;
    }
  }

  Future<RemoteAppConfig> _load() async {
    try {
      final config = await ref.read(appConfigRepositoryProvider).fetch();
      if (!ref.mounted) return config;
      state = config;
      _loaded = true;
      _retries = 0;
      _lifecycle?.dispose();
      _lifecycle = null;
    } catch (e) {
      if (!ref.mounted) return RemoteAppConfig.defaults;
      debugPrint(
        'app-config failed, using ${_loaded ? 'last' : 'defaults'}: $e',
      );
      if (!_loaded) _scheduleRetry();
    }
    return state;
  }

  void _scheduleRetry() {
    final delays = retryDelays;
    final delay = delays[math.min(_retries, delays.length - 1)];
    _retries++;
    _retry?.cancel();
    _retry = Timer(delay, () {
      _retry = null;
      load();
    });
    // Back in the foreground: don't wait for the timer.
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        if (!_loaded) load();
      },
    );
  }
}

/// The server's app configuration. Splash calls `loadForSplash()` before
/// routing.
final remoteAppConfigProvider =
    NotifierProvider<RemoteAppConfigNotifier, RemoteAppConfig>(
      RemoteAppConfigNotifier.new,
    );
