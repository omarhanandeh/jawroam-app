// Loads the mock API fixtures from `assets/mock_api/` (T-0.9).

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_response.dart';
import '../network/dio_provider.dart';
import 'mock_delay.dart';
import 'mock_localization.dart';

// So that importing this file is enough for `fail`.
export 'mock_errors.dart';

/// Reads fixtures for the mock repositories.
///
/// A mock repository answers in one line:
///
/// ```dart
/// Future<Home> fetchHome() => _fixtures.data('home.json', Home.fromJson);
///
/// Future<Home> fetchHome() => _fixtures.fail('maintenance'); // mock_errors.dart
/// ```
///
/// Both wait [MockDelay] first. File names and formats are listed in
/// `assets/mock_api/README.md`.
///
/// Like the server, the fixtures answer in the language [languageCode]
/// gives at the time of each call (the app's language, as sent in
/// `Accept-Language`): in English, destination and country names are
/// rewritten by [MockLocalization]. Without [languageCode] they stay as the
/// files have them, in Arabic.
class MockFixtures {
  MockFixtures({AssetBundle? bundle, this.languageCode})
    : bundle = bundle ?? rootBundle;

  /// Where the fixtures are.
  static const String root = 'assets/mock_api';

  final AssetBundle bundle;

  /// The language to answer in, read on every load; `null` is Arabic.
  final String Function()? languageCode;

  /// Waits [MockDelay], then returns the success fixture [name]'s `data`
  /// parsed by [parse], exactly as a real repository parses a response.
  ///
  /// For the variant files (`checkout_options_unavailable.json`,
  /// `checkout_options_coupon.json`) pass [variant], the key inside the file.
  Future<T> data<T>(
    String name,
    T Function(Map<String, dynamic> data) parse, {
    String? variant,
  }) async {
    await MockDelay.wait();
    final body = await load(name, variant: variant);
    return ApiResponse.parse(body, parse).data;
  }

  /// The decoded fixture [name] (a path under [root], such as `home.json` or
  /// `errors/not_found.json`), without waiting. Each call returns a fresh
  /// copy, so callers may change it.
  ///
  /// Throws [ArgumentError] when [variant] isn't a key in the file. A missing
  /// file throws the bundle's error: both are mistakes in the mock, not API
  /// errors.
  Future<Map<String, dynamic>> load(String name, {String? variant}) async {
    final json = await _decode(name);
    if (MockLocalization.needed(languageCode?.call())) {
      final lists = [
        for (final list in MockLocalization.listFixtures) await _decode(list),
      ];
      MockLocalization.toEnglish(json, MockLocalization.englishNames(lists));
    }
    if (variant == null) return json;
    final body = json[variant];
    if (body is! Map<String, dynamic>) {
      throw ArgumentError.value(
        variant,
        'variant',
        'not in $name (has ${json.keys.join(', ')})',
      );
    }
    return body;
  }

  /// Puts the destination names in [json] (decoded JSON the mock made or
  /// kept itself, such as a created order) in the current language, by
  /// code, as [load] does for the files. Returns [json], changed in place.
  Future<T> localize<T>(T json) async {
    final lists = [
      for (final list in MockLocalization.listFixtures) await _decode(list),
    ];
    final names = MockLocalization.needed(languageCode?.call())
        ? MockLocalization.englishNames(lists)
        : MockLocalization.arabicNames(lists);
    return MockLocalization.setCodeNames(json, names);
  }

  Future<Map<String, dynamic>> _decode(String name) async =>
      jsonDecode(await bundle.loadString('$root/$name'))
          as Map<String, dynamic>;
}

/// The fixtures every mock repository reads, in the app's language.
final mockFixturesProvider = Provider<MockFixtures>(
  (ref) => MockFixtures(languageCode: () => ref.read(apiLanguageCodeProvider)),
);
