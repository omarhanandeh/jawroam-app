// The copies of `GET /devices` and `GET /devices/check` kept on the phone
// (API.md §3.6, §3.7), in SharedPreferences.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/device.dart';

/// The last list, with the `ETag` to revalidate it.
class CachedCatalog {
  const CachedCatalog({required this.catalog, this.etag});

  final DeviceCatalog catalog;
  final String? etag;
}

/// The last check of this phone, with what it was checked against.
class CachedCheck {
  const CachedCheck({
    required this.platform,
    required this.model,
    required this.result,
    required this.checkedAt,
    this.dataVersion,
  });

  final String platform;
  final String model;
  final DeviceCheckResult result;
  final DateTime checkedAt;

  /// The list's `data_version` the check was made with, when known.
  final String? dataVersion;
}

/// Reads and writes the copies. Anything unreadable reads as missing.
class DevicesCache {
  const DevicesCache(this._prefs);

  final SharedPreferences _prefs;

  /// One list per language: brand names and notes are localised.
  static String catalogKey(String languageCode) =>
      'device_catalog.$languageCode';

  static const String checkKey = 'device_check';

  CachedCatalog? readCatalog(String languageCode) {
    final json = _decode(_prefs.getString(catalogKey(languageCode)));
    final data = json?['data'];
    if (data is! Map) return null;
    final catalog = DeviceCatalog.fromJson(Map<String, dynamic>.from(data));
    final etag = json?['etag'];
    return CachedCatalog(catalog: catalog, etag: etag is String ? etag : null);
  }

  Future<void> writeCatalog(
    String languageCode, {
    required Map<String, dynamic> data,
    String? etag,
  }) => _prefs.setString(
    catalogKey(languageCode),
    jsonEncode({'etag': etag, 'data': data}),
  );

  CachedCheck? readCheck() {
    final json = _decode(_prefs.getString(checkKey));
    if (json == null) return null;
    final platform = json['platform'];
    final model = json['model'];
    final checkedAt = DateTime.tryParse('${json['checked_at']}');
    final result = json['result'];
    if (platform is! String ||
        model is! String ||
        checkedAt == null ||
        result is! Map) {
      return null;
    }
    final version = json['data_version'];
    return CachedCheck(
      platform: platform,
      model: model,
      checkedAt: checkedAt,
      dataVersion: version is String ? version : null,
      result: DeviceCheckResult.fromJson(Map<String, dynamic>.from(result)),
    );
  }

  Future<void> writeCheck(CachedCheck check) => _prefs.setString(
    checkKey,
    jsonEncode({
      'platform': check.platform,
      'model': check.model,
      'data_version': check.dataVersion,
      'checked_at': check.checkedAt.toUtc().toIso8601String(),
      'result': check.result.toJson(),
    }),
  );

  Map<String, dynamic>? _decode(String? raw) {
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic> ? json : null;
    } on FormatException {
      return null;
    }
  }
}
