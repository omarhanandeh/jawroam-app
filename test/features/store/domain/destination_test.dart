import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

Map<String, dynamic> _json({Object? type = 'country', Object? slug = 'x'}) => {
  'id': 1,
  'type': type,
  'code': 'XX',
  'slug': slug,
  'name': 'X',
  'name_alt': null,
  'flag_url': null,
  'image_url': null,
  'countries_count': null,
  'from_price': {'amount': 1, 'currency': 'JOD'},
  'is_popular': false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  test('parses destinations_country.json', () async {
    final list = await fixtures.data(
      'destinations_country.json',
      DestinationList.fromJson,
    );
    expect(list.items, hasLength(6));
    expect(list.total, 6);

    final turkey = list.items.first;
    expect(turkey.id, 7);
    expect(turkey.type, DestinationType.country);
    expect(turkey.code, 'TR');
    expect(turkey.slug, 'turkey');
    expect(turkey.name, 'تركيا');
    expect(turkey.nameAlt, 'Turkey');
    expect(turkey.flagUrl, 'https://jawroam.com/storage/flags/tr.svg');
    expect(turkey.imageUrl, isNotNull);
    expect(turkey.countriesCount, isNull);
    expect(turkey.fromPrice, const Money(2.5, 'JOD'));
    expect(turkey.isPopular, isTrue);
  });

  test(
    'parses destinations_region.json and destinations_global.json',
    () async {
      final regions = await fixtures.data(
        'destinations_region.json',
        DestinationList.fromJson,
      );
      expect(regions.items, hasLength(3));
      expect(
        regions.items.every((d) => d.type == DestinationType.region),
        isTrue,
      );
      expect(regions.items.first.countriesCount, 42);
      expect(regions.items.first.nameAlt, 'Europe');
      expect(regions.items.first.flagUrl, isNull);
      expect(regions.items.first.type.isRegionLike, isTrue);

      final global = await fixtures.data(
        'destinations_global.json',
        DestinationList.fromJson,
      );
      expect(global.items.single.type, DestinationType.global);
      expect(global.items.single.countriesCount, 120);
    },
  );

  test('name_alt is optional: missing, null or blank is null', () {
    expect(Destination.fromJson(_json()).nameAlt, isNull);
    expect(
      Destination.fromJson({..._json(), 'name_alt': '  '}).nameAlt,
      isNull,
    );
    expect(
      Destination.fromJson({..._json()}..remove('name_alt')).nameAlt,
      isNull,
    );
    final named = Destination.fromJson({..._json(), 'name_alt': 'Iks'});
    expect(named.nameAlt, 'Iks');
    expect(named == Destination.fromJson(_json()), isFalse);
  });

  test('an unknown or missing type counts as a country', () {
    expect(
      Destination.fromJson(_json(type: 'planet')).type,
      DestinationType.country,
    );
    expect(
      Destination.fromJson(_json(type: null)).type,
      DestinationType.country,
    );
  });

  test('a missing slug throws, and the list skips that row', () {
    expect(
      () => Destination.fromJson(_json(slug: null)),
      throwsFormatException,
    );

    final list = DestinationList.fromJson({
      'items': [_json(), _json(slug: null), 'junk'],
    });
    expect(list.items, hasLength(1));
    expect(list.total, 1, reason: 'a missing total is the item count');
  });

  test('a missing or invalid from_price is null', () {
    final json = _json()..['from_price'] = {'amount': 'abc'};
    expect(Destination.fromJson(json).fromPrice, isNull);
  });
}
