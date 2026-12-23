import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/domain/package_offers.dart';
import 'package:jawroam_app/features/store/data/catalogue_repository.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

Matcher _apiError(String code, {int? status}) => throwsA(
  isA<ApiException>()
      .having((e) => e.errorCode, 'errorCode', code)
      .having((e) => e.statusCode, 'statusCode', status ?? anything),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MockCatalogueRepository', () {
    final repo = MockCatalogueRepository(MockFixtures());

    test('fetchHome returns home.json', () async {
      final home = await repo.fetchHome();
      expect(home.banners, hasLength(5));
      expect(home.popular.first.slug, 'turkey');
      expect(home.tabs.countries, 6);
    });

    test('fetchDestinations returns the list for each type', () async {
      expect(
        (await repo.fetchDestinations(DestinationType.country)).items,
        hasLength(6),
      );
      expect(
        (await repo.fetchDestinations(DestinationType.region)).items,
        hasLength(3),
      );
      final global = await repo.fetchDestinations(DestinationType.global);
      expect(global.items.single.slug, 'global');
    });

    test('search filters the fixtures like the server (§3.3)', () async {
      Future<List<String>> slugs(String search) async => [
        for (final d in (await repo.fetchDestinations(
          DestinationType.country,
          search: search,
        )).items)
          d.slug,
      ];

      expect(await slugs('تركيا'), ['turkey']);
      expect(await slugs('tr'), ['turkey'], reason: 'code TR equals');
      expect(await slugs('TURK'), ['turkey'], reason: 'case-insensitive');
      expect(await slugs('arab emirates'), ['united-arab-emirates']);
      expect(await slugs('الامارات'), [
        'united-arab-emirates',
      ], reason: 'hamza');
      expect(await slugs('امارات'), ['united-arab-emirates'], reason: 'ال');
      expect(await slugs('السعوديه'), ['saudi-arabia'], reason: 'ة → ه');
      expect(await slugs('المتحده'), [
        'united-arab-emirates',
        'united-kingdom',
      ], reason: 'a word in the middle; ties keep the fixture order');
      expect(await slugs('  '), hasLength(6), reason: 'blank is no filter');

      final none = await repo.fetchDestinations(
        DestinationType.country,
        search: 'zzz',
      );
      expect(none.items, isEmpty);
      expect(none.total, 0);
    });

    test('a search of !<error_code> throws that error', () async {
      await expectLater(
        repo.fetchDestinations(DestinationType.country, search: '!maintenance'),
        _apiError('maintenance', status: 503),
      );
      // Any other "!" text is an ordinary search.
      final list = await repo.fetchDestinations(
        DestinationType.country,
        search: '!nothing',
      );
      expect(list.items, isEmpty);
    });

    test('fetchDestination returns the country page for a country', () async {
      final turkey = await repo.fetchDestination('turkey');
      expect(turkey.destination.slug, 'turkey');
      expect(turkey.offers.tabs, [PackageType.data, PackageType.unlimited]);
      expect(turkey.coveringRegions, isNotEmpty);

      final egypt = await repo.fetchDestination('egypt');
      expect(egypt.destination.slug, 'egypt');
      expect(egypt.destination.name, 'مصر');
      expect(egypt.packages, hasLength(turkey.packages.length));
    });

    test(
      'fetchDestination returns the region page for regions and global',
      () async {
        final europe = await repo.fetchDestination('europe');
        expect(europe.destination.type, DestinationType.region);
        expect(europe.coveredCountries, isNotEmpty);

        final global = await repo.fetchDestination('global');
        expect(global.destination.slug, 'global');
        expect(global.destination.type, DestinationType.global);
        expect(global.coveredCountries, isNotEmpty);
      },
    );

    test('an unknown slug throws 404 destination_not_found', () async {
      await expectLater(
        repo.fetchDestination('atlantis'),
        _apiError('destination_not_found', status: 404),
      );
    });
  });

  group('searchDestinations', () {
    var id = 0;
    Destination d(String code, String name, [String? nameAlt]) =>
        Destination.fromJson({
          'id': ++id,
          'slug': code.toLowerCase(),
          'code': code,
          'name': name,
          'name_alt': ?nameAlt,
        });

    final sa = d('SA', 'المملكة العربية السعودية', 'Saudi Arabia');
    final ae = d('AE', 'الإمارات العربية المتحدة', 'United Arab Emirates');
    final ro = d('RO', 'رومانيا', 'Romania');
    final om = d('OM', 'عُمان', 'Oman');
    final xk = d('XK', 'كوسوفو', 'Kosovo');
    final eu = d('EU-3', 'أوروبا', 'Europe');
    final all = [sa, ae, ro, om, xk, eu];

    List<String> codes(String query) => [
      for (final x in searchDestinations(all, query)) x.code,
    ];

    test('folds Arabic on both sides', () {
      expect(codes('الامارات'), ['AE']);
      expect(codes('الإمارات'), ['AE']);
      expect(codes('السعودية'), ['SA']);
      expect(codes('السعوديه'), ['SA']);
      expect(codes('السُّعُودِيّة'), ['SA'], reason: 'tashkeel');
      expect(codes('الامـارات'), ['AE'], reason: 'tatweel');
      expect(codes('عمان'), ['OM'], reason: 'damma in the name');
      expect(codes('EU-٣'), ['EU-3'], reason: 'Arabic-Indic digits');
      expect(codes('eu-۳'), ['EU-3'], reason: 'Persian digits');
      expect(codes('OMAN'), ['OM', 'RO'], reason: 'case; rOMANia');
    });

    test('matches anywhere, including a word after ال', () {
      expect(codes('سعوديه'), ['SA']);
      expect(codes('امارات'), ['AE']);
      expect(codes('العربيه'), ['SA', 'AE']);
      expect(codes('arab'), ['SA', 'AE']);
    });

    test('ranks: equal, prefix, word prefix, anywhere', () {
      // Romania comes first in the list but only contains "om".
      expect(codes('om'), ['OM', 'RO']);
      // Europe starts with "e" (1); Emirates is a word in AE's name (2).
      expect(codes('e'), ['EU-3', 'AE']);
      // Words in SA and AE (2) before Romania and Oman, which only contain it.
      expect(codes('a'), ['SA', 'AE', 'RO', 'OM']);
      expect(codes('oman'), ['OM', 'RO'], reason: 'equal before inside');
    });

    test('a tie keeps the order of the list', () {
      expect(codes('ال'), ['SA', 'AE']);
      final reversed = all.reversed.toList();
      expect(
        [for (final x in searchDestinations(reversed, 'ال')) x.code],
        ['AE', 'SA'],
      );
    });

    test('a code matches only when it equals the query', () {
      expect(codes('x'), isEmpty);
      expect(codes('xk'), ['XK']);
      expect(codes('AE'), ['AE']);
    });

    test('a query that folds to nothing keeps the whole list', () {
      expect(identical(searchDestinations(all, '   '), all), isTrue);
      expect(identical(searchDestinations(all, 'ـــ'), all), isTrue);
      expect(identical(searchDestinations(all, 'َُ'), all), isTrue);
    });
  });

  group('DioCatalogueRepository', () {
    late FakeAdapter adapter;
    late DioCatalogueRepository repo;
    final fixtures = MockFixtures();
    final mock = MockCatalogueRepository(fixtures);

    setUp(() {
      adapter = FakeAdapter();
      repo = DioCatalogueRepository(
        createApiDio(
          baseUrl: 'https://api.test/api/v1/mobile',
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => null,
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    String lastUrl() => adapter.requests.last.uri.toString();

    test('GET /home parses home.json', () async {
      adapter.reply(200, await fixtures.load('home.json'));
      final home = await repo.fetchHome();

      expect(lastUrl(), 'https://api.test/api/v1/mobile/home');
      expect(adapter.requests.last.method, 'GET');
      final expected = await mock.fetchHome();
      expect(home.banners.map((b) => b.id), expected.banners.map((b) => b.id));
      expect(home.popular, expected.popular);
      expect(home.tabs.of(DestinationType.global), 1);
    });

    test('GET /destinations sends type and search', () async {
      for (final type in DestinationType.values) {
        adapter.reply(
          200,
          await fixtures.load('destinations_${type.wire}.json'),
        );
        final list = await repo.fetchDestinations(type);
        expect(
          lastUrl(),
          'https://api.test/api/v1/mobile/destinations?type=${type.wire}',
        );
        expect(list.items, (await mock.fetchDestinations(type)).items);
      }

      adapter.reply(200, await fixtures.load('destinations_country.json'));
      await repo.fetchDestinations(DestinationType.country, search: ' تركيا ');
      expect(adapter.requests.last.queryParameters, {
        'type': 'country',
        'search': 'تركيا',
      });

      adapter.reply(200, await fixtures.load('destinations_country.json'));
      await repo.fetchDestinations(DestinationType.country, search: '  ');
      expect(adapter.requests.last.queryParameters, {'type': 'country'});
    });

    test('GET /destinations/{slug} parses both page fixtures', () async {
      adapter.reply(200, await fixtures.load('destination_country.json'));
      final turkey = await repo.fetchDestination('turkey');
      expect(lastUrl(), 'https://api.test/api/v1/mobile/destinations/turkey');
      expect(turkey.destination.slug, 'turkey');
      expect(turkey.packages, hasLength(8));
      expect(turkey.offers.chips(PackageType.unlimited), hasLength(4));
      expect(turkey.offers.filterBy, PackageFilterBy.volume);

      adapter.reply(200, await fixtures.load('destination_region.json'));
      final europe = await repo.fetchDestination('europe');
      expect(europe.coveredCountries, hasLength(42));
      expect(europe.offers.chips(PackageType.unlimited), hasLength(5));
      expect(europe.offers.filterBy, PackageFilterBy.days);
    });

    test('maps errors to ApiException', () async {
      final notFound = await fixtures.load('errors/destination_not_found.json');
      adapter.reply(404, notFound['body'] as Object);
      await expectLater(
        repo.fetchDestination('atlantis'),
        _apiError('destination_not_found', status: 404),
      );

      adapter.reply(503, errorBody('maintenance'));
      await expectLater(repo.fetchHome(), _apiError('maintenance'));

      adapter.fail(DioExceptionType.connectionTimeout);
      await expectLater(
        repo.fetchDestinations(DestinationType.country),
        _apiError(ApiErrorCode.networkError),
      );

      adapter.reply(200, {
        'status': true,
        'message': 'OK',
        'data': {'packages': []},
      });
      await expectLater(
        repo.fetchDestination('turkey'),
        _apiError(ApiErrorCode.serverError),
      );
    });
  });

  test('the provider picks the implementation from the API mode', () {
    final mockContainer = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(ApiMode.mock)],
    );
    addTearDown(mockContainer.dispose);
    expect(
      mockContainer.read(catalogueRepositoryProvider),
      isA<MockCatalogueRepository>(),
    );

    final realContainer = ProviderContainer(
      overrides: [
        apiModeProvider.overrideWithValue(ApiMode.real),
        dioProvider.overrideWithValue(Dio()),
      ],
    );
    addTearDown(realContainer.dispose);
    expect(
      realContainer.read(catalogueRepositoryProvider),
      isA<DioCatalogueRepository>(),
    );
  });
}
