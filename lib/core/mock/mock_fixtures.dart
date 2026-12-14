// Loads the mock API fixtures from `assets/mock_api/` (T-0.9).

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_response.dart';
import 'mock_delay.dart';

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
class MockFixtures {
  MockFixtures({AssetBundle? bundle}) : bundle = bundle ?? rootBundle;

  /// Where the fixtures are.
  static const String root = 'assets/mock_api';

  final AssetBundle bundle;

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
    final text = await bundle.loadString('$root/$name');
    final json = jsonDecode(text) as Map<String, dynamic>;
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
}

/// The fixtures every mock repository reads.
final mockFixturesProvider = Provider<MockFixtures>((ref) => MockFixtures());
