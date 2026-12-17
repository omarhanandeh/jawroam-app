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

    test('counts duration chips per tab', () {
      expect(details.offers.durations(PackageType.data), const [
        DurationChip(days: 3, count: 1),
        DurationChip(days: 7, count: 1),
        DurationChip(days: 15, count: 1),
        DurationChip(days: 30, count: 1),
      ]);
      expect(details.offers.durations(PackageType.unlimited), const [
        DurationChip(days: 3, count: 1),
        DurationChip(days: 7, count: 1),
        DurationChip(days: 14, count: 1),
        DurationChip(days: 30, count: 1),
      ]);
    });

    test('filters by duration and finds a banner package', () {
      expect(
        details.offers.filter(PackageType.unlimited, days: 14).single.offerId,
        '318:14',
      );
      expect(details.offers.filter(PackageType.data), hasLength(4));
      expect(details.offers.filter(PackageType.data, days: 14), isEmpty);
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

    expect(details.offers.durations(PackageType.data), const [
      DurationChip(days: 15, count: 1),
      DurationChip(days: 30, count: 1),
    ]);
    // eSIM Access: one offer per period; Roamify: one offer for its own
    // duration. Both are capped per day (B-8.1).
    expect(details.offers.durations(PackageType.unlimited), const [
      DurationChip(days: 3, count: 1),
      DurationChip(days: 7, count: 1),
      DurationChip(days: 10, count: 1),
      DurationChip(days: 14, count: 1),
      DurationChip(days: 30, count: 1),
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
    expect(offers.durations(PackageType.data), const [
      DurationChip(days: 1, count: 1),
      DurationChip(days: 7, count: 2),
      DurationChip(days: 30, count: 1),
    ]);
    expect(offers.durations(PackageType.unlimited), isEmpty);
    expect(offers.tabs, [PackageType.data]);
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
