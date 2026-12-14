// The server's app configuration, loaded at Splash (PLAN §0.1).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/splash/data/app_config_repository.dart';
import '../locale/locale_provider.dart';
import 'remote_app_config.dart';

export 'remote_app_config.dart';

/// Holds the [RemoteAppConfig]: [RemoteAppConfig.defaults] until [load]
/// succeeds, and also when it fails, so the app always has a usable config.
///
/// The router, checkout and Profile read the feature flags from here; no
/// other code reads them.
///
/// (The build-time `appConfigProvider` in `app_config.dart` is a different
/// thing: `API_BASE_URL` and the mock flag.)
class RemoteAppConfigNotifier extends Notifier<RemoteAppConfig> {
  bool _loaded = false;

  @override
  RemoteAppConfig build() {
    // The links come in the request's language: reload them after a
    // language switch, once Splash has loaded the config.
    ref.listen(localeProvider, (previous, next) {
      if (_loaded && previous != next) load();
    });
    return RemoteAppConfig.defaults;
  }

  /// Fetches `/app-config`. On failure keeps the current config (the
  /// defaults, or the last one loaded) and still completes normally.
  /// Returns the config in use afterwards.
  Future<RemoteAppConfig> load() async {
    try {
      state = await ref.read(appConfigRepositoryProvider).fetch();
      _loaded = true;
    } catch (e) {
      debugPrint(
        'app-config failed, using ${_loaded ? 'last' : 'defaults'}: $e',
      );
    }
    return state;
  }
}

/// The server's app configuration. Splash calls `load()` before routing.
final remoteAppConfigProvider =
    NotifierProvider<RemoteAppConfigNotifier, RemoteAppConfig>(
      RemoteAppConfigNotifier.new,
    );
