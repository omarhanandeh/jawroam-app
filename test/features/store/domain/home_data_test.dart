import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses home.json', () async {
    final home = await MockFixtures().data('home.json', HomeData.fromJson);

    expect(home.banners, hasLength(5));
    expect(
      home.banners.map((b) => b.link.type).toSet(),
      BannerLinkType.values.toSet(),
      reason: 'the fixture has one banner of each link type',
    );

    final none = home.banners.firstWhere(
      (b) => b.link.type == BannerLinkType.none,
    );
    expect(none.link.value, isNull);
    expect(none.link.destination, isNull);

    final url = home.banners.firstWhere(
      (b) => b.link.type == BannerLinkType.url,
    );
    expect(url.link.value, 'https://jawroam.com/ar/how-it-works');
    expect(url.link.destination, isNull);

    final region = home.banners.firstWhere(
      (b) => b.link.type == BannerLinkType.region,
    );
    expect(region.link.destination!.slug, 'europe');
    expect(region.link.destination!.type, DestinationType.region);

    final package = home.banners.firstWhere(
      (b) => b.link.type == BannerLinkType.package,
    );
    expect(package.link.packageId, 303);
    expect(package.link.destination!.slug, 'turkey');
    expect(package.link.destination!.type, DestinationType.country);
    expect(region.link.packageId, isNull);

    expect(home.popular, hasLength(4));
    expect(home.popular.first.slug, 'turkey');

    expect(home.featuredRegions.map((d) => (d.slug, d.type)), [
      ('europe', DestinationType.region),
      ('global', DestinationType.global),
    ], reason: 'the fixture has one region and one global destination');

    expect(home.tabs.countries, 6);
    expect(home.tabs.regions, 3);
    expect(home.tabs.global, 1);
    expect(home.tabs.of(DestinationType.region), 3);
  });

  test('an unknown link type is none; a bad banner is skipped', () {
    final home = HomeData.fromJson({
      'banners': [
        {
          'id': 1,
          'title': 'A',
          'image_url': 'https://x/a.jpg',
          'link': {'type': 'deeplink', 'value': 'x', 'destination': null},
        },
        {'id': 2, 'title': 'No image', 'image_url': null, 'link': null},
      ],
      'popular': null,
      'tabs': null,
    });
    expect(home.banners.single.link.type, BannerLinkType.none);
    expect(home.popular, isEmpty);
    expect(home.tabs.countries, 0);
  });

  group('featured_regions', () {
    Map<String, dynamic> region(int id, Object? type, String code) => {
      'id': id,
      'type': type,
      'code': code,
      'slug': 'r$id',
      'name': 'R$id',
    };

    test('a missing key is an empty list (older backends)', () {
      final home = HomeData.fromJson({'banners': [], 'popular': []});
      expect(home.featuredRegions, isEmpty);
    });

    test('null or a non-list is an empty list', () {
      expect(
        HomeData.fromJson({'featured_regions': null}).featuredRegions,
        isEmpty,
      );
      expect(
        HomeData.fromJson({'featured_regions': 'x'}).featuredRegions,
        isEmpty,
      );
    });

    test('only type decides region or global, never the code', () {
      final home = HomeData.fromJson({
        'featured_regions': [
          // A global code typed region stays a region...
          region(1, 'region', 'GL-139'),
          // ...and a region code typed global stays global.
          region(2, 'global', 'EU-42'),
        ],
      });
      expect(home.featuredRegions.map((d) => d.type), [
        DestinationType.region,
        DestinationType.global,
      ]);
    });

    test('keeps the server order', () {
      final home = HomeData.fromJson({
        'featured_regions': [
          region(3, 'global', 'GL-139'),
          region(1, 'region', 'EU-42'),
        ],
      });
      expect(home.featuredRegions.map((d) => d.id), [3, 1]);
    });

    test('skips countries, unknown types and invalid entries', () {
      final home = HomeData.fromJson({
        'featured_regions': [
          region(1, 'country', 'TR'),
          region(2, 'continent', 'AF-10'),
          region(3, null, 'XX'),
          {'id': 4, 'type': 'region'},
          'not an object',
          region(5, 'region', 'EU-42'),
        ],
      });
      expect(home.featuredRegions.map((d) => d.id), [5]);
    });
  });

  test('a package id sent as a number is accepted', () {
    final link = BannerLink.fromJson({
      'type': 'package',
      'value': 303,
      'destination': {'slug': 'turkey', 'type': 'country'},
    });
    expect(link.packageId, 303);
  });
}
