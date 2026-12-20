// T-R.1: DioCatalogueRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/store/data/catalogue_repository.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';

import 'contract.dart';

DestinationType _typeOf(SuccessCase c) => switch (c.fixture) {
  'destinations_region.json' => DestinationType.region,
  'destinations_global.json' => DestinationType.global,
  _ => DestinationType.country,
};

final catalogueContract = RepositoryContract<DioCatalogueRepository>(
  name: 'DioCatalogueRepository',
  build: DioCatalogueRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/home',
      call: (repo, _) => repo.fetchHome(),
      successes: const [SuccessCase('home.json')],
      verify: (result, c) {
        final home = result! as HomeData;
        expect(home.banners, hasLength((c.data['banners'] as List).length));
        expect(home.popular, hasLength((c.data['popular'] as List).length));
        expect(
          home.featuredRegions,
          hasLength((c.data['featured_regions'] as List).length),
          reason: 'a featured region was dropped',
        );
      },
    ),
    EndpointContract(
      method: 'GET',
      path: '/destinations',
      call: (repo, c) => repo.fetchDestinations(_typeOf(c)),
      successes: const [
        SuccessCase('destinations_country.json'),
        SuccessCase('destinations_region.json'),
        SuccessCase('destinations_global.json'),
      ],
      verify: (result, c) {
        final list = result! as DestinationList;
        final rows = c.data['items'] as List;
        expect(list.items, hasLength(rows.length), reason: 'a row was dropped');
        expect(list.total, c.data['total']);
        expect(list.items.map((d) => d.slug), [
          for (final row in rows) (row as Map)['slug'],
        ]);
        expect(list.items.map((d) => d.type).toSet(), {_typeOf(c)});
      },
    ),
    EndpointContract(
      method: 'GET',
      path: '/destinations/{slug}',
      call: (repo, c) => repo.fetchDestination(
        c.fixture == 'destination_region.json' ? 'europe' : 'turkey',
      ),
      successes: const [
        SuccessCase('destination_country.json'),
        SuccessCase('destination_region.json'),
      ],
      errors: const {'destination_not_found'},
      verify: (result, c) {
        final details = result! as DestinationDetails;
        final data = c.data;
        expect(details.destination.slug, (data['destination'] as Map)['slug']);
        expect(
          details.offers.all,
          hasLength((data['packages'] as List).length),
          reason: 'a package was dropped',
        );
        expect(
          details.coveredCountries,
          hasLength((data['covered_countries'] as List).length),
        );
        expect(
          details.coveringRegions,
          hasLength((data['covering_regions'] as List).length),
        );
      },
    ),
  ],
);

void main() => runContract(catalogueContract);
