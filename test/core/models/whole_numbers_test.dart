// The backend sends whole numbers without a decimal point (`"data_gb": 5`,
// `"amount": 9`), which `jsonDecode` gives as `int`. Every model that reads
// amounts, `data_gb`, `data_mb` and `daily_cap` must accept them, and the
// formatting after it must be the same as for `5.0` / `9.0`.

import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/json_read.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/utils/package_title.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';

import '../../helpers/titles.dart';

const _en = Locale('en');
const _ar = Locale('ar');

/// Decodes [source] as the app receives it from the network.
Map<String, dynamic> _json(String source) =>
    jsonDecode(source) as Map<String, dynamic>;

void main() {
  test('jsonDecode gives int for whole numbers (the case under test)', () {
    expect(_json('{"a": 5}')['a'], isA<int>());
    expect(_json('{"a": 5.0}')['a'], isA<double>());
  });

  group('Money', () {
    test('accepts a whole amount', () {
      final money = Money.fromJson(_json('{"amount": 9, "currency": "JOD"}'));
      expect(money.amount, 9);
      expect(money.format(_en), '9.00 JOD');
      expect(money.format(_ar), '9.00 د.أ');
      expect(money.isPositive, isTrue);
    });

    test('a whole amount equals the same amount with decimals', () {
      final whole = Money.fromJson(_json('{"amount": 9, "currency": "JOD"}'));
      final decimal = Money.fromJson(
        _json('{"amount": 9.0, "currency": "JOD"}'),
      );
      expect(whole.format(_en), decimal.format(_en));
      expect(whole.amount == decimal.amount, isTrue);
    });

    test('zero as an int', () {
      final zero = Money.fromJson(_json('{"amount": 0, "currency": "JOD"}'));
      expect(zero.isZero, isTrue);
      expect(zero.format(_en), '0.00 JOD');
    });

    test('readMoney accepts it too', () {
      expect(
        readMoney(_json('{"p": {"amount": 21, "currency": "JOD"}}')['p'])!
            .amount,
        21,
      );
    });
  });

  group('Package', () {
    test('a data package with whole data_gb, data_mb and prices', () {
      final package = Package.fromJson(
        _json('''{
          "offer_id": "303", "package_id": 303, "type": "data",
          "name": "Turkey 5GB 7 Days", "days": 7,
          "data_gb": 5, "data_mb": 5120, "daily_cap": null,
          "price": {"amount": 9, "currency": "JOD"},
          "original_price": {"amount": 10, "currency": "JOD"},
          "best_value": false, "popular": true, "speed": "4G/5G",
          "operators": [], "topup_supported": false,
          "validity_starts": "on_activation", "covered_countries_count": 1
        }'''),
      );
      expect(package.dataGb, 5);
      expect(package.dataMb, 5120);
      expect(package.price.amount, 9);
      expect(package.originalPrice!.amount, 10);
      expect(package.price.format(_en), '9.00 JOD');
      expect(
        PackageTitle.build(
          destinationName: 'Turkey',
          type: 'data',
          dataGb: package.dataGb,
          dataMb: package.dataMb,
          days: package.days,
          name: package.name,
          locale: _en,
        ),
        isolatedTitle('Turkey • 5 GB • 7 days'),
      );
    });

    test('data_mb sent as a whole double still reads as an int', () {
      final package = Package.fromJson(
        _json('''{
          "package_id": 1, "type": "data", "days": 7,
          "data_gb": 5.0, "data_mb": 5120.0,
          "price": {"amount": 9.0, "currency": "JOD"}
        }'''),
      );
      expect(package.dataGb, 5);
      expect(package.dataMb, 5120);
    });

    test('under 1 GB with whole data_mb shows MB', () {
      final package = Package.fromJson(
        _json('''{
          "package_id": 2, "type": "data", "days": 7,
          "data_gb": 0.49, "data_mb": 500,
          "price": {"amount": 3, "currency": "JOD"}
        }'''),
      );
      expect(package.dataMb, 500);
      expect(
        PackageTitle.dataLabel(
          type: 'data',
          dataGb: package.dataGb,
          dataMb: package.dataMb,
          locale: _en,
        ),
        '500 MB',
      );
    });

    test('an unlimited package with a whole daily_cap', () {
      final package = Package.fromJson(
        _json('''{
          "offer_id": "318:7", "package_id": 318, "type": "unlimited",
          "days": 7, "data_gb": null, "data_mb": null,
          "daily_cap": {"data_gb": 1, "data_mb": 1024,
                        "after_cap": "512 Kbps", "period": "day"},
          "price": {"amount": 21, "currency": "JOD"}
        }'''),
      );
      final cap = package.dailyCap!;
      expect(cap.dataGb, 1);
      expect(cap.dataMb, 1024);
      expect(cap.perDay, isTrue);
      expect(cap.afterCap, '512 Kbps');
      expect(package.price.format(_en), '21.00 JOD');
    });

    test('a daily_cap with only a whole data_gb', () {
      final cap = DailyCap.fromJsonOrNull(
        _json(
          '{"cap": {"data_gb": 2, "data_mb": null, "period": null}}',
        )['cap'],
      )!;
      expect(cap.dataGb, 2);
      expect(cap.dataMb, isNull);
      expect(cap.perDay, isFalse);
    });
  });

  test('Destination.from_price accepts a whole amount', () {
    final destination = Destination.fromJson(
      _json('''{
        "id": 1, "type": "country", "code": "TR", "slug": "turkey",
        "name": "Turkey", "countries_count": null,
        "from_price": {"amount": 4, "currency": "JOD"}, "is_popular": true
      }'''),
    );
    expect(destination.fromPrice!.amount, 4);
    expect(destination.fromPrice!.format(_en), '4.00 JOD');
  });

  test('the json readers', () {
    expect(readNum(5), 5);
    expect(readNum(5.5), 5.5);
    expect(readInt(5), 5);
    expect(readInt(5.0), 5);
    expect(readInt(5.5), isNull, reason: 'not a whole number');
  });
}
