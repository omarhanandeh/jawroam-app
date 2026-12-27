// The app's own random id, sent as `X-Device-Id` (API.md §1.1) for the
// server's per-device limits. Not a hardware or advertising id.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'prefs.dart';

/// Makes the device id (a UUID v4) once per install and keeps it in the
/// platform's secure storage. It never changes afterwards, not even on
/// sign-out.
///
/// With [installPrefs] (iOS), an id left by an earlier install is replaced:
/// the Keychain survives an uninstall and the preferences don't, so a
/// missing [installedKey] means this install has no id yet (as in
/// `SecureSessionStore`).
class DeviceIdStore {
  DeviceIdStore({
    FlutterSecureStorage? storage,
    SharedPreferences? installPrefs,
  }) : this._(storage ?? const FlutterSecureStorage(), installPrefs);

  DeviceIdStore._(this._storage, this._installPrefs);

  static const String key = 'device_id';

  /// In the preferences: the id in the secure storage is this install's.
  static const String installedKey = 'device_id_installed';

  /// What the server accepts (API.md §1.1).
  static final RegExp _valid = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

  final FlutterSecureStorage _storage;
  final SharedPreferences? _installPrefs;

  Future<String?>? _id;

  /// The id, made and saved on the first call. Calls share one read, so
  /// requests sent together at startup get the same id.
  ///
  /// Never throws. `null` when the secure storage can't be read or written:
  /// a stored id is then never replaced, and an id that wouldn't last isn't
  /// used. The next call tries again.
  Future<String?> read() => _id ??= _load();

  Future<String?> _load() async {
    try {
      final prefs = _installPrefs;
      final own = prefs == null || (prefs.getBool(installedKey) ?? false);
      final stored = own ? await _storage.read(key: key) : null;
      if (stored != null && _valid.hasMatch(stored)) return stored;

      final id = const Uuid().v4();
      await _storage.write(key: key, value: id);
      await prefs?.setBool(installedKey, true);
      return id;
    } catch (_) {
      _id = null;
      return null;
    }
  }
}

final deviceIdStoreProvider = Provider<DeviceIdStore>(
  (ref) => DeviceIdStore(
    // Android deletes its secure storage with the app.
    installPrefs: defaultTargetPlatform == TargetPlatform.iOS
        ? ref.watch(sharedPreferencesProvider)
        : null,
  ),
);
