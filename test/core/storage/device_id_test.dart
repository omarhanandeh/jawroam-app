import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/storage/device_id.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// Secure storage whose reads or writes can fail.
class _FlakyStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};
  bool failReads = false;
  bool failWrites = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final args = invocation.namedArguments;
    final key = args[#key] as String?;
    if (invocation.memberName == #read) {
      return Future<String?>(() {
        if (failReads) throw PlatformException(code: 'locked');
        return values[key];
      });
    }
    if (invocation.memberName == #write) {
      return Future<void>(() {
        if (failWrites) throw PlatformException(code: 'locked');
        values[key!] = args[#value] as String;
      });
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<Map<String, String>> stored() =>
      const FlutterSecureStorage().readAll();

  test('makes a UUID v4 once and keeps it in secure storage', () async {
    final id = await DeviceIdStore().read();
    expect(id, matches(_uuidV4));
    expect(await stored(), {DeviceIdStore.key: id});
    // A restart: a new store over the same storage.
    expect(await DeviceIdStore().read(), id);
  });

  test('requests sent together at the first start share one id', () async {
    final store = DeviceIdStore();
    final ids = await Future.wait([store.read(), store.read(), store.read()]);
    expect(ids.toSet(), hasLength(1));
    expect(await stored(), {DeviceIdStore.key: ids.first});
  });

  test('signing out keeps the id', () async {
    final id = await DeviceIdStore().read();
    await SecureSessionStore().clear();
    expect(await DeviceIdStore().read(), id);
  });

  test('a stored value the server would refuse is replaced', () async {
    FlutterSecureStorage.setMockInitialValues({DeviceIdStore.key: 'short'});
    expect(await DeviceIdStore().read(), matches(_uuidV4));
  });

  test('a failed read gives null and never replaces the id', () async {
    final storage = _FlakyStorage();
    final id = await DeviceIdStore(storage: storage).read();
    storage.failReads = true;
    final store = DeviceIdStore(storage: storage);
    expect(await store.read(), isNull);
    expect(storage.values[DeviceIdStore.key], id);
    // The next request tries again.
    storage.failReads = false;
    expect(await store.read(), id);
  });

  test('an id that could not be saved is not used', () async {
    final storage = _FlakyStorage()..failWrites = true;
    final store = DeviceIdStore(storage: storage);
    expect(await store.read(), isNull);
    storage.failWrites = false;
    final id = await store.read();
    expect(id, matches(_uuidV4));
    expect(storage.values[DeviceIdStore.key], id);
  });

  test('on iOS a reinstall makes a new id; Android has no check', () async {
    Future<String?> readOn(TargetPlatform platform) async {
      debugDefaultTargetPlatformOverride = platform;
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
        ],
      );
      try {
        return await container.read(deviceIdStoreProvider).read();
      } finally {
        container.dispose();
        debugDefaultTargetPlatformOverride = null;
      }
    }

    SharedPreferences.setMockInitialValues({});
    final first = await readOn(TargetPlatform.iOS);
    expect(await readOn(TargetPlatform.iOS), first);
    // The preferences go with the app; the Keychain stays.
    SharedPreferences.setMockInitialValues({});
    final second = await readOn(TargetPlatform.iOS);
    expect(second, matches(_uuidV4));
    expect(second, isNot(first));
    expect(await readOn(TargetPlatform.iOS), second);

    SharedPreferences.setMockInitialValues({});
    expect(await readOn(TargetPlatform.android), second);
  });
}
