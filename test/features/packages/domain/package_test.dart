import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';

import '../../../helpers/titles.dart';

Map<String, dynamic> _data() => {
  'offer_id': '303',
  'package_id': 303,
  'type': 'data',
  'name': 'Turkey 5GB 30 Days',
  'days': 30,
  'data_gb': 5.0,
  'data_mb': 5120,
  'daily_cap': null,
  'price': {'amount': 13.5, 'currency': 'JOD'},
  'original_price': {'amount': 15.0, 'currency': 'JOD'},
  'best_value': true,
  'popular': false,
  'speed': '4G/5G',
  'operators': ['Turkcell', 'Vodafone'],
  'topup_supported': false,
  'validity_starts': 'on_first_use',
  'covered_countries_count': 1,
};

Map<String, dynamic> _unlimited({Object? period = 'day'}) => {
  ..._data(),
  'offer_id': '318:7',
  'package_id': 318,
  'type': 'unlimited',
  'name': 'Turkey Unlimited',
  'days': 7,
  'data_gb': null,
  'data_mb': null,
  'daily_cap': {
    'data_gb': 1,
    'data_mb': 1024,
    'after_cap': '512 Kbps',
    'period': period,
  },
  'original_price': null,
  'best_value': false,
};

const _ar = Locale('ar');
const _en = Locale('en');

void main() {
  test('parses a data package', () {
    final p = Package.fromJson(_data());
    expect(p.offerId, '303');
    expect(p.packageId, 303);
    expect(p.type, PackageType.data);
    expect(p.isUnlimited, isFalse);
    expect(p.days, 30);
    expect(p.dataGb, 5);
    expect(p.dataMb, 5120);
    expect(p.dailyCap, isNull);
    expect(p.price, const Money(13.5, 'JOD'));
    expect(p.originalPrice, const Money(15, 'JOD'));
    expect(p.hasDiscount, isTrue);
    expect(p.bestValue, isTrue);
    expect(p.popular, isFalse);
    expect(p.speed, '4G/5G');
    expect(p.operators, ['Turkcell', 'Vodafone']);
    expect(p.validityStarts, ValidityStarts.onFirstUse);
    expect(p.coveredCountriesCount, 1);
  });

  test('parses an eSIM Access unlimited offer with a per-day cap', () {
    final p = Package.fromJson(_unlimited());
    expect(p.type, PackageType.unlimited);
    expect(p.offerId, '318:7');
    expect(p.dataGb, isNull);
    expect(p.dailyCap!.dataGb, 1);
    expect(p.dailyCap!.dataMb, 1024);
    expect(p.dailyCap!.afterCap, '512 Kbps');
    expect(p.dailyCap!.perDay, isTrue);
    expect(p.hasDiscount, isFalse);
  });

  test('a Roamify cap (period null) or an unknown period is not per day', () {
    expect(
      Package.fromJson(_unlimited(period: null)).dailyCap!.perDay,
      isFalse,
    );
    expect(
      Package.fromJson(_unlimited(period: 'week')).dailyCap!.perDay,
      isFalse,
    );
  });

  test('an unknown type throws (lists skip it)', () {
    expect(
      () => Package.fromJson({..._data(), 'type': 'daily'}),
      throwsFormatException,
    );
  });

  test('missing required fields throw', () {
    for (final key in ['package_id', 'type', 'days', 'price']) {
      expect(
        () => Package.fromJson({..._data(), key: null}),
        throwsFormatException,
        reason: key,
      );
    }
  });

  test('unknown or missing optional values fall back', () {
    final p = Package.fromJson({
      ..._data(),
      'offer_id': null,
      'validity_starts': 'on_purchase',
      'speed': '',
      'operators': null,
      'best_value': 'yes',
      'original_price': null,
      'covered_countries_count': null,
    });
    expect(p.offerId, '303');
    expect(p.validityStarts, isNull);
    expect(p.speed, isNull);
    expect(p.operators, isEmpty);
    expect(p.bestValue, isFalse);
    expect(p.hasDiscount, isFalse);
    expect(p.coveredCountriesCount, 1);

    final u = Package.fromJson({..._unlimited(), 'offer_id': null});
    expect(u.offerId, '318:7');
  });

  test('builds the localised title', () {
    final data = Package.fromJson(_data());
    expect(data.title('تركيا', _ar), isolatedTitle('تركيا • 5 GB • 30 يوم'));
    expect(data.title('Turkey', _en), isolatedTitle('Turkey • 5 GB • 30 days'));
    expect(data.title(null, _en), 'Turkey 5GB 30 Days');

    final unlimited = Package.fromJson(_unlimited());
    expect(
      unlimited.title('Turkey', _en),
      isolatedTitle('Turkey • Unlimited • 7 days'),
    );
    expect(unlimited.dataLabel(_en), 'Unlimited');

    final small = Package.fromJson({
      ..._data(),
      'data_gb': 0.5,
      'data_mb': 512,
    });
    expect(small.dataLabel(_en), '512 MB');
  });
}
