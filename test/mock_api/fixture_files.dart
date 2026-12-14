// Reads the mock API fixtures from disk for the fixture tests.

import 'dart:convert';
import 'dart:io';

const String fixturesDir = 'assets/mock_api';

/// Files whose top level is `{variant: successBody}` instead of one body.
const Set<String> variantFixtures = {
  'checkout_options_unavailable.json',
  'checkout_options_coupon.json',
};

/// Decodes `assets/mock_api/<name>`.
Object? readFixture(String name) =>
    jsonDecode(File('$fixturesDir/$name').readAsStringSync());

/// The top-level fixture file names (success and variant files).
List<String> successFixtureNames() => _jsonNames(Directory(fixturesDir));

/// The error fixture names, as `<error_code>.json`.
List<String> errorFixtureNames() =>
    _jsonNames(Directory('$fixturesDir/errors'));

List<String> _jsonNames(Directory dir) {
  return [
    for (final entity in dir.listSync())
      if (entity is File && entity.path.endsWith('.json'))
        entity.uri.pathSegments.last,
  ]..sort();
}
