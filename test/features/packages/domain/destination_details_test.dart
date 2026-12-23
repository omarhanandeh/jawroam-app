import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/domain/package_offers.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  Future<DestinationDetails> load(String name) =>
      fixtures.data(name, DestinationDetails.fromJson);

  group('destination_country.json', () {
    late DestinationDetails details;
    setUp(() async => details = await load('destination_country.json'));

    test('parses', () {
      expect(details.destination.slug, 'turkey');
      expect(details.destination.type, DestinationType.country);
      expect(details.coveredCountries, isEmpty);
      expect(details.packages, hasLength(8));
      expect(details.coveringRegions.map((d) => d.slug), ['europe', 'global']);
      expect(details.coveringRegions.last.type, DestinationType.global);
    });

    test('groups offers into the Data and Unlimited tabs', () {
      final offers = details.offers;
      expect(offers.tabs, [PackageType.data, PackageType.unlimited]);
      expect(offers.initialTab, PackageType.data);
      expect(offers.ofType(PackageType.data).map((p) => p.offerId), [
        '304',
        '301',
        '302',
        '303',
      ]);
      expect(offers.ofType(PackageType.unlimited).map((p) => p.offerId), [
        '318:3',
        '318:7',
        '318:14',
        '318:30',
      ]);
      expect(
        offers.ofType(PackageType.unlimited).every((p) => p.dailyCap!.perDay),
        isTrue,
      );
    });

    test('filter_by volume: Data chips by amount, Unlimited by days', () {
      expect(details.offers.filterBy, PackageFilterBy.volume);
      expect(details.offers.chips(PackageType.data), const [
        PackageChip.volume(512, count: 1),
        PackageChip.volume(1024, count: 1),
        PackageChip.volume(3072, count: 1),
        PackageChip.volume(5120, count: 1),
      ]);
      expect(details.offers.chips(PackageType.unlimited), const [
        PackageChip.days(3, count: 1),
        PackageChip.days(7, count: 1),
        PackageChip.days(14, count: 1),
        PackageChip.days(30, count: 1),
      ]);
    });

    test('filters by chip and finds a banner package', () {
      expect(
        details.offers.filter(PackageType.unlimited, value: 14).single.offerId,
        '318:14',
      );
      expect(details.offers.filter(PackageType.data), hasLength(4));
      expect(
        details.offers.filter(PackageType.data, value: 3072).single.offerId,
        '302',
      );
      // A Data chip is MB, not days.
      expect(details.offers.filter(PackageType.data, value: 15), isEmpty);
      expect(details.offers.firstOfPackage(303)!.offerId, '303');
      expect(details.offers.firstOfPackage(318)!.offerId, '318:3');
      expect(details.offers.firstOfPackage(999), isNull);
    });
  });

  test('parses destination_region.json', () async {
    final details = await load('destination_region.json');
    expect(details.destination.type, DestinationType.region);
    expect(details.destination.countriesCount, 42);
    expect(details.coveredCountries, hasLength(42));
    expect(details.coveredCountries.first.code, 'DE');
    expect(details.coveredCountries.first.name, 'ألمانيا');
    expect(details.coveredCountries.first.flagUrl, isNotNull);
    expect(details.coveringRegions, isEmpty);

    expect(details.offers.filterBy, PackageFilterBy.days);
    expect(details.offers.chips(PackageType.data), const [
      PackageChip.days(15, count: 1),
      PackageChip.days(30, count: 1),
    ]);
    // eSIM Access: one offer per period; Roamify: one offer for its own
    // duration. Both are capped per day (B-8.1).
    expect(details.offers.chips(PackageType.unlimited), const [
      PackageChip.days(3, count: 1),
      PackageChip.days(7, count: 1),
      PackageChip.days(10, count: 1),
      PackageChip.days(14, count: 1),
      PackageChip.days(30, count: 1),
    ]);
    final unlimited = details.offers.ofType(PackageType.unlimited);
    expect(unlimited.where((p) => p.packageId == 460).map((p) => p.days), [
      3,
      7,
      14,
      30,
    ]);
    expect(unlimited.first.dailyCap!.perDay, isTrue);
    final roamify = unlimited.singleWhere((p) => p.packageId == 450);
    expect(roamify.days, 10);
    expect(roamify.dailyCap!.perDay, isTrue);
    expect(roamify.validityStarts, isNull);
  });

  test('counts several offers with the same duration', () {
    final offers = PackageOffers([
      for (final (id, days) in [(1, 7), (2, 7), (3, 30), (4, 1)])
        Package.fromJson({
          'package_id': id,
          'type': 'data',
          'days': days,
          'data_gb': 1,
          'data_mb': 1024,
          'price': {'amount': id, 'currency': 'JOD'},
        }),
    ]);
    expect(offers.chips(PackageType.data), const [
      PackageChip.days(1, count: 1),
      PackageChip.days(7, count: 2),
      PackageChip.days(30, count: 1),
    ]);
    expect(offers.chips(PackageType.unlimited), isEmpty);
    expect(offers.tabs, [PackageType.data]);
  });

  group('filter_by', () {
    Map<String, dynamic> offer(int id, {int days = 7, num? gb, int? mb}) => {
      'package_id': id,
      'type': 'data',
      'days': days,
      'data_gb': gb,
      'data_mb': mb,
      'price': {'amount': id, 'currency': 'JOD'},
    };

    DestinationDetails details(Object? filterBy, List<Object> packages) =>
        DestinationDetails.fromJson({
          'destination': {'id': 1, 'type': 'country', 'slug': 'x', 'name': 'X'},
          'packages': packages,
          'filter_by': ?filterBy,
        });

    test('missing or unknown is days', () {
      for (final value in [null, 'supplier', 3]) {
        expect(
          details(value, [offer(1)]).offers.filterBy,
          PackageFilterBy.days,
          reason: '$value',
        );
      }
      expect(details('days', [offer(1)]).offers.filterBy, PackageFilterBy.days);
    });

    test('volume groups by data_mb, else data_gb, smallest first', () {
      final offers = details('volume', [
        offer(1, days: 7, gb: 5, mb: 5120),
        offer(2, days: 30, gb: 5, mb: 5120),
        offer(3, days: 7, gb: 1),
        offer(4, days: 15, gb: 3, mb: 3072),
        offer(5, days: 3, gb: 0.5, mb: 500),
        // No amount: only under "All".
        offer(6, days: 7),
      ]).offers;
      expect(offers.chips(PackageType.data), const [
        PackageChip.volume(500, count: 1),
        PackageChip.volume(1024, count: 1),
        PackageChip.volume(3072, count: 1),
        PackageChip.volume(5120, count: 2),
      ]);
      expect(
        offers.filter(PackageType.data, value: 5120).map((p) => p.packageId),
        [1, 2],
      );
      expect(offers.filter(PackageType.data), hasLength(6));
    });

    test('Unlimited keeps its duration chips', () {
      final offers = details('volume', [
        offer(1, gb: 1, mb: 1024),
        {
          'package_id': 9,
          'type': 'unlimited',
          'days': 10,
          'price': {'amount': 9, 'currency': 'JOD'},
        },
      ]).offers;
      expect(offers.groupingOf(PackageType.data), PackageFilterBy.volume);
      expect(offers.groupingOf(PackageType.unlimited), PackageFilterBy.days);
      expect(offers.chips(PackageType.unlimited), const [
        PackageChip.days(10, count: 1),
      ]);
    });
  });

  test('skips offers with an unknown type; opens Unlimited when no Data', () {
    final details = DestinationDetails.fromJson({
      'destination': {'id': 1, 'type': 'country', 'slug': 'x', 'name': 'X'},
      'covered_countries': null,
      'packages': [
        {
          'package_id': 1,
          'type': 'daily',
          'days': 1,
          'price': {'amount': 1, 'currency': 'JOD'},
        },
        {
          'package_id': 2,
          'type': 'unlimited',
          'days': 7,
          'daily_cap': null,
          'price': {'amount': 9, 'currency': 'JOD'},
        },
      ],
      'covering_regions': null,
    });
    expect(details.packages.single.packageId, 2);
    expect(details.packages.single.dailyCap, isNull);
    expect(details.offers.initialTab, PackageType.unlimited);
    expect(details.coveredCountries, isEmpty);
  });

  test('no offers: no tabs', () {
    final offers = PackageOffers(const []);
    expect(offers.isEmpty, isTrue);
    expect(offers.tabs, isEmpty);
    expect(offers.initialTab, isNull);
  });

  test('a missing destination throws', () {
    expect(
      () => DestinationDetails.fromJson({'packages': []}),
      throwsFormatException,
    );
  });
}
