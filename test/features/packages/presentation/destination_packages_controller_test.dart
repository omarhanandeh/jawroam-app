import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/domain/package_offers.dart';
import 'package:jawroam_app/features/packages/presentation/destination_packages_controller.dart';

Package _offer(int id, PackageType type, int days, {bool best = false}) {
  final unlimited = type == PackageType.unlimited;
  return Package(
    offerId: unlimited ? '$id:$days' : '$id',
    packageId: id,
    type: type,
    name: 'P$id',
    days: days,
    dataGb: unlimited ? null : 1,
    dataMb: unlimited ? null : 1024,
    dailyCap: null,
    price: Money(days, 'JOD'),
    originalPrice: null,
    bestValue: best,
    popular: false,
    speed: null,
    operators: const [],
    topupSupported: false,
    validityStarts: null,
    coveredCountriesCount: 1,
  );
}

void main() {
  const data = PackageType.data;
  const unlimited = PackageType.unlimited;

  final offers = PackageOffers([
    _offer(1, data, 7),
    _offer(2, data, 7),
    _offer(3, data, 30),
    _offer(9, unlimited, 3),
    _offer(9, unlimited, 7),
  ]);

  group('PackagesSelection.initial', () {
    test('selects the first offer of the first tab', () {
      final s = PackagesSelection.initial(offers);
      expect(s.tab, data);
      expect(s.chip, isNull);
      expect(s.offerId, '1');
    });

    test('selects the offer of ?package_id= and opens its tab', () {
      final s = PackagesSelection.initial(offers, packageId: 9);
      expect(s.tab, unlimited);
      expect(s.offerId, '9:3');
      expect(s.selected(offers)!.days, 3);
      expect(PackagesSelection.initial(offers, packageId: 3).offerId, '3');
    });

    test('an unknown ?package_id= falls back to the first offer', () {
      final s = PackagesSelection.initial(offers, packageId: 404);
      expect(s.tab, data);
      expect(s.offerId, '1');
    });

    test('opens Unlimited when there are no data offers', () {
      final only = PackageOffers([_offer(9, unlimited, 7)]);
      final s = PackagesSelection.initial(only);
      expect(s.tab, unlimited);
      expect(s.offerId, '9:7');
    });

    test('selects nothing without offers', () {
      final s = PackagesSelection.initial(PackageOffers(const []));
      expect(s.tab, isNull);
      expect(s.offerId, isNull);
      expect(s.visible(PackageOffers(const [])), isEmpty);
    });
  });

  group('changes', () {
    test('a tab shows All, its first offer, then the one picked there', () {
      var s = PackagesSelection.initial(offers).selectChip(offers, 30);
      expect(s.offerId, '3');

      s = s.selectTab(offers, unlimited);
      expect(s.tab, unlimited);
      expect(s.chip, isNull);
      expect(s.offerId, '9:3');

      s = s.selectOffer(offers.ofType(unlimited)[1]);
      s = s.selectTab(offers, data);
      expect(s.offerId, '3');
      expect(s.chip, isNull);
      expect(s.selectTab(offers, unlimited).offerId, '9:7');
    });

    test('a duration keeps the selected offer when it has it', () {
      var s = PackagesSelection.initial(offers)
          .selectOffer(offers.ofType(data)[1]);
      s = s.selectChip(offers, 7);
      expect(s.offerId, '2');
      expect(s.visible(offers).map((p) => p.offerId), ['1', '2']);

      s = s.selectChip(offers, 30);
      expect(s.offerId, '3');
      expect(s.visible(offers).map((p) => p.offerId), ['3']);

      s = s.selectChip(offers, null);
      expect(s.offerId, '3');
      expect(s.visible(offers), hasLength(3));
    });

    test('an offer of another tab is ignored', () {
      final s = PackagesSelection.initial(offers);
      expect(s.selectOffer(offers.ofType(unlimited).first).offerId, '1');
    });
  });

  test('checkout gets package_id and always the offer days', () {
    expect(
      checkoutLocationFor(_offer(3, data, 30)),
      '/checkout?package_id=3&days=30',
    );
    expect(
      checkoutLocationFor(_offer(9, unlimited, 7)),
      '/checkout?package_id=9&days=7',
    );
    expect(
      checkoutLocationFor(_offer(9, unlimited, 7), slug: 'turkey'),
      '/checkout?package_id=9&days=7&slug=turkey',
    );
  });
}
