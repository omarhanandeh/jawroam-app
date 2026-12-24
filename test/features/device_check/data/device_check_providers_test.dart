// The device check's state: the catalogue kept on the phone and
// revalidated with If-None-Match, and the once-a-day check of this phone
// that feeds the compat banners.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/features/device_check/data/device_check_providers.dart';
import 'package:jawroam_app/features/device_check/data/devices_cache.dart';
import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _data(String version, {String name = 'Galaxy S23'}) => {
  'brands': [
    {'id': 'samsung', 'name': 'سامسونج', 'devices_count': 1},
  ],
  'items': [
    {
      'id': 'samsung-galaxy-s23',
      'brand': {'id': 'samsung', 'name': 'سامسونج'},
      'name': name,
      'search_terms': [name],
      'esim': 'supported',
      'popular': true,
      'note': null,
    },
  ],
  'total': 1,
  'data_version': version,
};

const _network = ApiException(errorCode: ApiErrorCode.networkError);

/// Answers from [data] with ETag `"<data_version>"`; counts the calls.
class _FakeRepository implements DevicesRepository {
  Map<String, dynamic> data = _data('v1');
  Object? listError;
  Object? checkError;
  DeviceCheckStatus checkStatus = DeviceCheckStatus.supported;
  final List<String?> etags = [];
  final List<String> checks = [];

  /// Holds the list until completed, to see the copy shown first.
  Completer<void>? gate;

  @override
  Future<DevicesFetch> fetchDevices({String? etag}) async {
    etags.add(etag);
    await gate?.future;
    if (listError != null) throw listError!;
    final current = '"${data['data_version']}"';
    if (etag == current) return const DevicesFetch.notModified();
    return DevicesFetch(
      catalog: DeviceCatalog.fromJson(data),
      data: data,
      etag: current,
    );
  }

  @override
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  }) async {
    checks.add('$platform:$model:${manufacturer ?? '-'}');
    if (checkError != null) throw checkError!;
    if (checkStatus == DeviceCheckStatus.unknown) {
      return DeviceCheckResult(status: checkStatus, model: model);
    }
    return DeviceCheckResult(
      status: checkStatus,
      model: model,
      device: DeviceCatalog.fromJson(data).items.first,
    );
  }
}

void main() {
  late _FakeRepository repo;
  late SharedPreferences prefs;
  late DateTime now;

  Future<ProviderContainer> container({
    ClientInfo client = const ClientInfo(
      platform: 'android',
      appVersion: '1.0.0',
      deviceModel: 'SM-S911B',
      manufacturer: 'samsung',
    ),
  }) async {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clientInfoProvider.overrideWithValue(client),
        apiLanguageCodeProvider.overrideWithValue('ar'),
        devicesRepositoryProvider.overrideWithValue(repo),
        deviceCheckClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = _FakeRepository();
    now = DateTime.utc(2026, 12, 20, 9);
  });

  /// Lets the background revalidation (and the check it starts) finish.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  group('deviceCatalogProvider', () {
    test('without a copy, waits for the server and keeps the answer', () async {
      final c = await container();
      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);

      final catalog = await c.read(deviceCatalogProvider.future);
      expect(catalog.dataVersion, 'v1');
      expect(repo.etags, [null]);
      final saved = DevicesCache(prefs).readCatalog('ar');
      expect(saved?.etag, '"v1"');
      expect(saved?.catalog.items.single.name, 'Galaxy S23');
    });

    test('shows the copy at once, then a 304 keeps it', () async {
      await DevicesCache(prefs)
          .writeCatalog('ar', data: _data('v1'), etag: '"v1"');
      repo.gate = Completer();
      final c = await container();
      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);

      final first = await c.read(deviceCatalogProvider.future);
      expect(first.dataVersion, 'v1', reason: 'the copy, before the server');
      repo.gate!.complete();
      await settle();
      expect(repo.etags, ['"v1"'], reason: 'revalidated with If-None-Match');
      expect(c.read(deviceCatalogProvider).value?.dataVersion, 'v1');
    });

    test('a new list replaces the copy and is saved', () async {
      await DevicesCache(prefs)
          .writeCatalog('ar', data: _data('v1'), etag: '"v1"');
      repo.data = _data('v2', name: 'Galaxy S23 FE');
      final c = await container();
      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);

      await c.read(deviceCatalogProvider.future);
      await settle();
      final shown = c.read(deviceCatalogProvider).value!;
      expect(shown.dataVersion, 'v2');
      expect(shown.items.single.name, 'Galaxy S23 FE');
      expect(DevicesCache(prefs).readCatalog('ar')?.etag, '"v2"');
    });

    test('offline with a copy: the copy stays, no error', () async {
      await DevicesCache(prefs)
          .writeCatalog('ar', data: _data('v1'), etag: '"v1"');
      repo.listError = _network;
      final c = await container();
      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);

      await c.read(deviceCatalogProvider.future);
      await settle();
      final state = c.read(deviceCatalogProvider);
      expect(state.hasError, isFalse);
      expect(state.value?.dataVersion, 'v1');
    });

    test('offline without a copy is an error', () async {
      repo.listError = _network;
      final c = await container();
      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        c.read(deviceCatalogProvider.future),
        throwsA(isA<ApiException>()),
      );
    });

    test('one copy per language', () async {
      await DevicesCache(prefs)
          .writeCatalog('en', data: _data('v1'), etag: '"v1"');
      expect(DevicesCache(prefs).readCatalog('ar'), isNull);
      expect(DevicesCache(prefs).readCatalog('en'), isNotNull);
    });
  });

  group('deviceCheckProvider', () {
    test('checks this phone and feeds the compat banner', () async {
      final c = await container();
      expect(c.read(compatStateProvider), CompatState.unknown);

      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, ['android:SM-S911B:samsung']);
      expect(
        c.read(compatStateProvider),
        const CompatState(
          status: CompatStatus.supported,
          deviceName: 'Galaxy S23',
        ),
      );
    });

    test('at most once a day per model and data version', () async {
      await DevicesCache(prefs)
          .writeCatalog('ar', data: _data('v1'), etag: '"v1"');
      var c = await container();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(1));

      // A restart reads the copy: the banner is right before any call.
      c = await container();
      expect(c.read(compatStateProvider).status, CompatStatus.supported);
      now = now.add(const Duration(hours: 23));
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(1), reason: 'still the same day');

      now = now.add(const Duration(hours: 2));
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(2), reason: 'more than a day old');

      await DevicesCache(prefs)
          .writeCatalog('ar', data: _data('v2'), etag: '"v2"');
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(3), reason: 'a new data version');
    });

    test(
      'another model is checked again, the old answer isn\'t shown',
      () async {
        var c = await container();
        await c.read(deviceCheckProvider.notifier).checkIfStale();

        c = await container(
          client: const ClientInfo(
            platform: 'android',
            appVersion: '1.0.0',
            deviceModel: 'SM-A145F',
          ),
        );
        expect(c.read(compatStateProvider), CompatState.unknown);
        await c.read(deviceCheckProvider.notifier).checkIfStale();
        expect(repo.checks.last, 'android:SM-A145F:-');
      },
    );

    test('a new list makes the check run again', () async {
      final c = await container();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(1));

      final sub = c.listen(deviceCatalogProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(deviceCatalogProvider.future);
      await settle();
      expect(repo.checks, hasLength(2), reason: 'checked against v1 now');
    });

    test('no model: unknown, without a call', () async {
      final c = await container(
        client: const ClientInfo(platform: 'ios', appVersion: '1.0.0'),
      );
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, isEmpty);
      expect(
        c.read(deviceCheckProvider).result?.status,
        DeviceCheckStatus.unknown,
      );
      expect(c.read(compatStateProvider), CompatState.unknown);
    });

    test('unsupported shows the warning banner, varies its own; unknown is '
        'neutral', () async {
      for (final (status, banner) in [
        (DeviceCheckStatus.unsupported, CompatStatus.unsupported),
        (DeviceCheckStatus.varies, CompatStatus.varies),
        (DeviceCheckStatus.unknown, CompatStatus.unknown),
      ]) {
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        repo.checkStatus = status;
        final c = await container();
        await c.read(deviceCheckProvider.notifier).checkIfStale();
        expect(c.read(compatStateProvider).status, banner, reason: '$status');
      }
    });

    test('force checks again within the day (debug re-check)', () async {
      final c = await container();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(1));
      repo.checkStatus = DeviceCheckStatus.varies;
      await c.read(deviceCheckProvider.notifier).checkIfStale(force: true);
      expect(repo.checks, hasLength(2));
      expect(c.read(compatStateProvider).status, CompatStatus.varies);
    });

    test('a failure keeps the last answer', () async {
      var c = await container();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      now = now.add(const Duration(days: 2));
      repo.checkError = _network;
      c = await container();
      await c.read(deviceCheckProvider.notifier).checkIfStale();
      expect(repo.checks, hasLength(2));
      expect(c.read(compatStateProvider).status, CompatStatus.supported);
      expect(c.read(deviceCheckProvider).checking, isFalse);
    });
  });
}
