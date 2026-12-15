import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/mock/mock_localization.dart';

import '../../mock_api/fixture_files.dart';

final _arabic = RegExp(r'[؀-ۿ]');

/// Every `name` of an object that is a destination or a country (it has
/// `name_alt`, or a `code`), with where it is.
List<(String, String)> _placeNames(Object? node, String path) {
  final found = <(String, String)>[];
  if (node is List) {
    for (final (i, item) in node.indexed) {
      found.addAll(_placeNames(item, '$path[$i]'));
    }
  } else if (node is Map<String, dynamic>) {
    final name = node['name'];
    if (name is String &&
        (node.containsKey('name_alt') || node['code'] is String)) {
      found.add((path, name));
    }
    for (final MapEntry(:key, :value) in node.entries) {
      found.addAll(_placeNames(value, '$path.$key'));
    }
  }
  return found;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(rootBundle.clear);

  MockFixtures fixtures(String lang) => MockFixtures(languageCode: () => lang);

  Future<Map<String, dynamic>> data(String lang, String name) async =>
      (await fixtures(lang).load(name))['data'] as Map<String, dynamic>;

  test('Arabic, or no language, keeps the fixtures as they are', () async {
    for (final f in [MockFixtures(), fixtures('ar')]) {
      final row =
          ((await f.load('destinations_country.json'))['data']
              as Map)['items'][0];
      expect(row['name'], 'تركيا');
      expect(row['name_alt'], 'Turkey');
    }
  });

  test('English swaps name and name_alt on every Destination', () async {
    final list = await data('en', 'destinations_country.json');
    expect(list['items'][0]['name'], 'Turkey');
    expect(list['items'][0]['name_alt'], 'تركيا');

    final home = await data('en', 'home.json');
    expect(home['popular'][0]['name'], 'Turkey');

    final page = await data('en', 'destination_country.json');
    expect(page['destination']['name'], 'Turkey');
    expect(
      [for (final r in page['covering_regions']) r['name']],
      ['Europe', 'Global'],
    );
    expect(page['covering_regions'][0]['name_alt'], 'أوروبا');
  });

  test(
    'English names covered countries and order destinations by code',
    () async {
      final region = await data('en', 'destination_region.json');
      expect(
        [for (final c in region['covered_countries'].take(7)) c['name']],
        [
          'Germany',
          'France',
          'Italy',
          'Spain',
          'Netherlands',
          'Turkey',
          'United Kingdom',
        ],
      );
      // Every covered country has an English name.
      for (final c in region['covered_countries']) {
        expect(c['name'], matches(RegExp(r'^[A-Za-z ]+$')), reason: c['code']);
      }
      // The API sends no name_alt there, and the mock doesn't add one.
      expect(region['covered_countries'][0].containsKey('name_alt'), isFalse);

      final order = await data('en', 'esim_ready.json');
      expect(order['order']['package']['destination']['name'], 'Turkey');
      final page2 = await data('en', 'esims_list_page2.json');
      final europe = [
        for (final o in page2['items'])
          if (o['package']['destination']['code'] == 'EU-42')
            o['package']['destination']['name'],
      ];
      expect(europe, ['Europe']);
    },
  );

  test('the language is read on every load', () async {
    var lang = 'ar';
    final f = MockFixtures(languageCode: () => lang);
    Future<String> first() async =>
        ((await f.load('home.json'))['data'] as Map)['popular'][0]['name'];
    expect(await first(), 'تركيا');
    lang = 'en';
    expect(await first(), 'Turkey');
  });

  test(
    'in English, no fixture has an Arabic destination or country name',
    () async {
      for (final name in successFixtureNames()) {
        final json = await fixtures('en').load(name);
        for (final (path, value) in _placeNames(json, name)) {
          expect(value, isNot(matches(_arabic)), reason: path);
        }
      }
    },
  );

  test('a row without an English name keeps its Arabic name', () {
    final json = {
      'name': 'تركيا',
      'name_alt': null,
      'covered': [
        {'code': 'XX', 'name': 'مكان'},
      ],
    };
    MockLocalization.toEnglish(json, const {});
    expect(json['name'], 'تركيا');
    expect(json['name_alt'], isNull);
    expect((json['covered']! as List)[0]['name'], 'مكان');
  });
}
