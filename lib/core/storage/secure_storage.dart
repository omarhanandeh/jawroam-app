// The stored session: the token and the last known user (API.md §1.6).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import 'prefs.dart';

/// A token with the user it belongs to.
@immutable
class StoredSession {
  const StoredSession({required this.token, required this.user});

  /// Opaque (`{id}|{random}`): never parsed.
  final String token;
  final User user;

  Map<String, dynamic> toJson() => {'token': token, 'user': user.toJson()};

  /// Throws [FormatException] (or a cast error) when [json] isn't a session.
  factory StoredSession.fromJson(Map<String, dynamic> json) {
    final token = json['token'];
    final user = json['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw const FormatException('Invalid stored session');
    }
    return StoredSession(token: token, user: User.fromJson(user));
  }

  @override
  bool operator ==(Object other) =>
      other is StoredSession && other.token == token && other.user == user;

  @override
  int get hashCode => Object.hash(token, user);
}

/// Keeps the session across restarts.
///
/// The token and the user are always written and cleared together: there's
/// never a token without its user, or a user without its token.
abstract class SessionStore {
  /// The saved session, or `null` when there's none (or it can't be read).
  Future<StoredSession?> read();

  Future<void> write(StoredSession session);

  Future<void> clear();
}

/// A [SessionStore] in the platform's secure storage (Keychain / Keystore).
///
/// Both values live under one key as one JSON document, so a write or a
/// clear can never leave one without the other.
///
/// With [installPrefs] (iOS), a session left by an earlier install is
/// dropped: the Keychain survives an uninstall, so a reinstalled app would
/// start signed in, maybe on a phone that changed hands. The preferences
/// don't survive it, so a missing [installedKey] there means this is the
/// first launch of this install.
class SecureSessionStore implements SessionStore {
  SecureSessionStore({
    FlutterSecureStorage? storage,
    SharedPreferences? installPrefs,
  }) : this._(storage ?? const FlutterSecureStorage(), installPrefs);

  SecureSessionStore._(this._storage, this._installPrefs);

  /// The key holding `{token, user}`.
  static const String key = 'session';

  /// In the preferences: this install has claimed the secure storage.
  static const String installedKey = 'session_store_installed';

  final FlutterSecureStorage _storage;
  final SharedPreferences? _installPrefs;

  /// Whether this install has still to claim the secure storage.
  bool get _firstLaunch =>
      _installPrefs != null && !(_installPrefs.getBool(installedKey) ?? false);

  /// On the first launch of an install, deletes what an earlier install
  /// left. If the delete fails, the next launch tries again.
  Future<void> _dropEarlierInstall() async {
    try {
      await _storage.delete(key: key);
    } catch (_) {
      return;
    }
    await _installPrefs!.setBool(installedKey, true);
  }

  @override
  Future<StoredSession?> read() async {
    if (_firstLaunch) {
      await _dropEarlierInstall();
      return null;
    }
    final String? text;
    try {
      text = await _storage.read(key: key);
    } catch (_) {
      // Unreadable (for example after a Keystore reset): start as a guest.
      return null;
    }
    if (text == null) return null;
    try {
      return StoredSession.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      // Corrupt or from an older format: drop it.
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(StoredSession session) async {
    await _storage.write(key: key, value: jsonEncode(session.toJson()));
    // A session written by this install is its own.
    if (_firstLaunch) await _installPrefs!.setBool(installedKey, true);
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: key);
    } catch (_) {
      // Nothing more to do: the in-memory session is already cleared.
    }
  }
}

/// Where the session is saved. Tests override it with an in-memory store.
final sessionStoreProvider = Provider<SessionStore>(
  (ref) => SecureSessionStore(
    // Android deletes its secure storage with the app.
    installPrefs: defaultTargetPlatform == TargetPlatform.iOS
        ? ref.watch(sharedPreferencesProvider)
        : null,
  ),
);
