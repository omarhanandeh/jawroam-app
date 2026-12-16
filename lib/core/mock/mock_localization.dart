// Makes the mock answer in the app's language, as the server does through
// `Accept-Language` (API.md §2.2). The fixtures carry Arabic names, the
// API's default; in English the mock rewrites them while it loads a fixture.
//
// - A `Destination` (any object with `name_alt`: lists, `home.popular`, the
//   header of 02 and 03, `covering_regions`) swaps `name` and `name_alt`.
// - Objects with a `code` and a `name` but no `name_alt` (`covered_countries`
//   and `order.package.destination`) get the English name for their code:
//   the `name_alt` of the destination rows in `destinations_*.json`, or
//   [MockLocalization.extraEnglishNames] for countries no list has.
// - Website links (`*_url` values on jawroam.com, such as
//   `links.devices_url`) move from `/ar/` to `/en/`, as the server sends
//   them in the request's language.
//
// Nothing else is translated: messages and banner titles stay Arabic.
//
// Data the mock made itself (orders created with `POST /orders`, kept in
// `MockOrderBook`) may hold names in the language of the moment it was
// made; [MockLocalization.setCodeNames] puts them in the current language
// by code, in either direction.

/// Rewrites decoded fixtures for a language.
abstract final class MockLocalization {
  /// The list fixtures whose rows give each code's English name.
  static const List<String> listFixtures = [
    'destinations_country.json',
    'destinations_region.json',
    'destinations_global.json',
  ];

  /// English names of the countries that appear only in `covered_countries`
  /// (they have no row, so no `name_alt`, in any list fixture).
  static const Map<String, String> extraEnglishNames = {
    'DE': 'Germany',
    'FR': 'France',
    'IT': 'Italy',
    'ES': 'Spain',
    'NL': 'Netherlands',
    'PT': 'Portugal',
    'BE': 'Belgium',
    'AT': 'Austria',
    'CH': 'Switzerland',
    'GR': 'Greece',
    'IE': 'Ireland',
    'PL': 'Poland',
    'SE': 'Sweden',
    'NO': 'Norway',
    'DK': 'Denmark',
    'FI': 'Finland',
    'CZ': 'Czechia',
    'HU': 'Hungary',
    'RO': 'Romania',
    'BG': 'Bulgaria',
    'HR': 'Croatia',
    'SI': 'Slovenia',
    'SK': 'Slovakia',
    'LU': 'Luxembourg',
    'MT': 'Malta',
    'CY': 'Cyprus',
    'EE': 'Estonia',
    'LV': 'Latvia',
    'LT': 'Lithuania',
    'IS': 'Iceland',
    'LI': 'Liechtenstein',
    'UA': 'Ukraine',
    'RS': 'Serbia',
    'ME': 'Montenegro',
    'MK': 'North Macedonia',
    'AL': 'Albania',
    'BA': 'Bosnia and Herzegovina',
    'MD': 'Moldova',
    'MC': 'Monaco',
    'AD': 'Andorra',
  };

  /// Whether [languageCode] needs the fixtures rewritten. Arabic is what
  /// they hold.
  static bool needed(String? languageCode) =>
      languageCode != null && languageCode != 'ar';

  /// Code → English name, from the decoded [lists] (`destinations_*.json`
  /// bodies) and [extraEnglishNames].
  static Map<String, String> englishNames(
    Iterable<Map<String, dynamic>> lists,
  ) {
    final names = <String, String>{...extraEnglishNames};
    for (final body in lists) {
      final items = (body['data'] as Map<String, dynamic>?)?['items'];
      if (items is! List) continue;
      for (final row in items.whereType<Map<String, dynamic>>()) {
        final code = row['code'];
        final alt = row['name_alt'];
        if (code is String && alt is String && alt.isNotEmpty) {
          names[code] = alt;
        }
      }
    }
    return names;
  }

  /// Code → Arabic name, from the `name` of the rows in the decoded [lists]
  /// (`destinations_*.json` bodies, as the files hold them).
  static Map<String, String> arabicNames(Iterable<Map<String, dynamic>> lists) {
    final names = <String, String>{};
    for (final body in lists) {
      final items = (body['data'] as Map<String, dynamic>?)?['items'];
      if (items is! List) continue;
      for (final row in items.whereType<Map<String, dynamic>>()) {
        final code = row['code'];
        final name = row['name'];
        if (code is String && name is String && name.isNotEmpty) {
          names[code] = name;
        }
      }
    }
    return names;
  }

  /// Sets `name` from [names] on every object in [json] that has a `code`
  /// and a `name` but no `name_alt` (`order.package.destination`,
  /// `covered_countries`), whatever language it's in now. Codes [names]
  /// doesn't have keep their name. Returns [json].
  static T setCodeNames<T>(T json, Map<String, String> names) {
    void walk(Object? node) {
      if (node is List) {
        node.forEach(walk);
        return;
      }
      if (node is! Map<String, dynamic>) return;
      if (node['name'] is String && !node.containsKey('name_alt')) {
        if (node['code'] case final String code) {
          if (names[code] case final String name) node['name'] = name;
        }
      }
      node.values.forEach(walk);
    }

    walk(json);
    return json;
  }

  /// [url] in English when it's a page of the website in Arabic
  /// (`https://jawroam.com/ar/…` → `https://jawroam.com/en/…`); any other
  /// URL as it is.
  static String englishSiteUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.host != 'jawroam.com' ||
        uri.pathSegments.isEmpty ||
        uri.pathSegments.first != 'ar') {
      return url;
    }
    return uri
        .replace(pathSegments: ['en', ...uri.pathSegments.skip(1)])
        .toString();
  }

  /// Rewrites every name in [json] in place, using [englishNames] for
  /// objects without `name_alt`. Returns [json].
  static T toEnglish<T>(T json, Map<String, String> englishNames) {
    _walk(json, englishNames);
    return json;
  }

  static void _walk(Object? node, Map<String, String> names) {
    if (node is List) {
      for (final item in node) {
        _walk(item, names);
      }
      return;
    }
    if (node is! Map<String, dynamic>) return;

    final name = node['name'];
    if (name is String) {
      if (node.containsKey('name_alt')) {
        final alt = node['name_alt'];
        // A row without an English name keeps the Arabic one, which is what
        // the app then shows in both places.
        if (alt is String && alt.isNotEmpty) {
          node['name'] = alt;
          node['name_alt'] = name;
        }
      } else if (node['code'] case final String code) {
        final english = names[code];
        if (english != null) node['name'] = english;
      }
    }
    for (final key in [...node.keys]) {
      if (node[key] case final String url when key.endsWith('_url')) {
        node[key] = englishSiteUrl(url);
      }
    }
    for (final value in node.values) {
      _walk(value, names);
    }
  }
}
