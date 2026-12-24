// The state behind the device check (09) and the compat banners: the
// catalogue (`GET /devices`, API.md §3.6) and this phone's check
// (`GET /devices/check`, §3.7), both kept on the phone.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../../core/storage/prefs.dart';
import '../domain/device.dart';
import 'devices_cache.dart';
import 'devices_repository.dart';

final devicesCacheProvider = Provider<DevicesCache>(
  (ref) => DevicesCache(ref.watch(sharedPreferencesProvider)),
);

/// The current time, for the once-a-day check. Tests override it.
final deviceCheckClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// How long a check of this phone stays current.
const Duration deviceCheckMaxAge = Duration(days: 1);

/// The catalogue in the app's language (read again when it changes: brand
/// names and notes are localised).
///
/// The copy on the phone shows at once and is then revalidated with
/// `If-None-Match`: a 304 keeps it, a new list replaces it (and saves it),
/// and a failure keeps it without an error. With no copy it waits for the
/// server, and a failure is the provider's error (the page's retry).
class DeviceCatalogNotifier extends AsyncNotifier<DeviceCatalog> {
  @override
  Future<DeviceCatalog> build() async {
    final language = ref.watch(apiLanguageCodeProvider);
    final cached = ref.read(devicesCacheProvider).readCatalog(language);
    if (cached != null) {
      // After this build has returned, so the update lands on its state.
      unawaited(Future(() => _revalidate(language, cached.etag)));
      return cached.catalog;
    }
    final fetched = await _fetch(language, null);
    // Without an ETag the server can't answer 304, so this is the list.
    return fetched ?? const DeviceCatalog();
  }

  /// Checks the copy again (pull to refresh). While a list is showing, a
  /// failure keeps it and is thrown, so the page can say the refresh
  /// failed; without one it reloads, and the failure is the page's error
  /// view.
  Future<void> refresh() async {
    final language = ref.read(apiLanguageCodeProvider);
    final cached = ref.read(devicesCacheProvider).readCatalog(language);
    if (cached == null || !state.hasValue) {
      ref.invalidateSelf();
      await future.catchError((Object _) => const DeviceCatalog());
      return;
    }
    await _revalidate(language, cached.etag, rethrowFailure: true);
  }

  Future<void> _revalidate(
    String language,
    String? etag, {
    bool rethrowFailure = false,
  }) async {
    try {
      final fresh = await _fetch(language, etag);
      if (fresh != null && ref.mounted) state = AsyncData(fresh);
    } catch (_) {
      // Offline or failing: the copy stays.
      if (rethrowFailure) rethrow;
    }
  }

  /// The list, saved; `null` when the copy is still current (304).
  Future<DeviceCatalog?> _fetch(String language, String? etag) async {
    final result = await ref
        .read(devicesRepositoryProvider)
        .fetchDevices(etag: etag);
    final catalog = result.catalog;
    if (catalog == null) return null;
    await ref
        .read(devicesCacheProvider)
        .writeCatalog(language, data: result.data!, etag: result.etag);
    // A new data version makes the phone's check stale.
    if (ref.mounted) {
      unawaited(ref.read(deviceCheckProvider.notifier).checkIfStale());
    }
    return catalog;
  }
}

final deviceCatalogProvider =
    AsyncNotifierProvider.autoDispose<DeviceCatalogNotifier, DeviceCatalog>(
      DeviceCatalogNotifier.new,
      retry: (_, _) => null,
    );

/// This phone's check: the last [result] (`null` before the first one), and
/// whether a check is running.
class DeviceCheckState {
  const DeviceCheckState({this.result, this.checking = false});

  final DeviceCheckResult? result;
  final bool checking;
}

/// This phone's check, from the copy on the phone, refreshed by
/// [checkIfStale] at launch.
class DeviceCheckNotifier extends Notifier<DeviceCheckState> {
  static const Set<String> _platforms = {'ios', 'android'};

  @override
  DeviceCheckState build() {
    final client = ref.read(clientInfoProvider);
    final model = client.deviceModel;
    if (model == null || !_platforms.contains(client.platform)) {
      return DeviceCheckState(
        result: DeviceCheckResult(
          status: DeviceCheckStatus.unknown,
          model: model,
        ),
      );
    }
    final cached = ref.read(devicesCacheProvider).readCheck();
    if (cached != null &&
        cached.platform == client.platform &&
        cached.model == model) {
      return DeviceCheckState(result: cached.result);
    }
    return const DeviceCheckState();
  }

  /// Checks this phone unless the copy on the phone is current: the same
  /// platform and model, checked less than [deviceCheckMaxAge] ago, against
  /// the same list `data_version` (when a list is on the phone). Without a
  /// model there's nothing to check: the result is `unknown`. A failure
  /// keeps the last result. [force] checks even when the copy is current
  /// (the debug "re-check now" on 09).
  Future<void> checkIfStale({bool force = false}) async {
    if (state.checking) return;
    final client = ref.read(clientInfoProvider);
    final model = client.deviceModel;
    final platform = client.platform;
    if (model == null || !_platforms.contains(platform)) return;

    final cache = ref.read(devicesCacheProvider);
    final language = ref.read(apiLanguageCodeProvider);
    final version = cache.readCatalog(language)?.catalog.dataVersion;
    final now = ref.read(deviceCheckClockProvider)();
    final cached = cache.readCheck();
    if (!force &&
        cached != null &&
        cached.platform == platform &&
        cached.model == model &&
        now.difference(cached.checkedAt) < deviceCheckMaxAge &&
        !now.isBefore(cached.checkedAt) &&
        (version == null || version == cached.dataVersion)) {
      return;
    }

    state = DeviceCheckState(result: state.result, checking: true);
    try {
      final result = await ref
          .read(devicesRepositoryProvider)
          .check(
            platform: platform,
            model: model,
            manufacturer: client.manufacturer,
          );
      await cache.writeCheck(
        CachedCheck(
          platform: platform,
          model: model,
          result: result,
          checkedAt: now,
          dataVersion: version,
        ),
      );
      if (ref.mounted) state = DeviceCheckState(result: result);
    } catch (_) {
      if (ref.mounted) state = DeviceCheckState(result: state.result);
    }
  }
}

final deviceCheckProvider =
    NotifierProvider<DeviceCheckNotifier, DeviceCheckState>(
      DeviceCheckNotifier.new,
    );
