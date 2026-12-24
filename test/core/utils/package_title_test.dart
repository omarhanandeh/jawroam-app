import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/utils/package_title.dart';

import '../../helpers/titles.dart';

void main() {
  const ar = Locale('ar');
  const en = Locale('en');

  String title({
    String? destination = 'تركيا',
    String type = 'data',
    num? dataGb = 5,
    int? dataMb = 5120,
    int? days = 7,
    String name = 'Turkey 5GB 7 Days',
    Locale locale = ar,
  }) {
    return PackageTitle.build(
      destinationName: destination,
      type: type,
      dataGb: dataGb,
      dataMb: dataMb,
      days: days,
      name: name,
      locale: locale,
    );
  }

  group('the "Package titles" table', () {
    test('data, 1 GB or more', () {
      expect(title(), isolatedTitle('تركيا • 5 GB • 7 أيام'));
      expect(
        title(destination: 'Turkey', locale: en),
        isolatedTitle('Turkey • 5 GB • 7 days'),
      );
    });

    test('data, under 1 GB', () {
      expect(
        title(dataGb: 0.49, dataMb: 500),
        isolatedTitle('تركيا • 500 MB • 7 أيام'),
      );
      expect(
        title(destination: 'Turkey', dataGb: 0.49, dataMb: 500, locale: en),
        isolatedTitle('Turkey • 500 MB • 7 days'),
      );
    });

    test('unlimited', () {
      expect(
        title(type: 'unlimited', dataGb: null, dataMb: null),
        isolatedTitle('تركيا • غير محدودة • 7 أيام'),
      );
      expect(
        title(
          destination: 'Turkey',
          type: 'unlimited',
          dataGb: null,
          dataMb: null,
          locale: en,
        ),
        isolatedTitle('Turkey • Unlimited • 7 days'),
      );
    });
  });

  group('Arabic plural forms', () {
    const expected = {
      1: 'يوم واحد',
      2: 'يومين',
      3: '3 أيام',
      7: '7 أيام',
      10: '10 أيام',
      11: '11 يوم',
      15: '15 يوم',
      30: '30 يوم',
      100: '100 يوم',
    };
    for (final MapEntry(key: days, value: text) in expected.entries) {
      test('$days days → $text', () {
        expect(PackageTitle.daysLabel(days, ar), text);
        expect(title(days: days), isolatedTitle('تركيا • 5 GB • $text'));
      });
    }

    test('English singular and plural', () {
      expect(PackageTitle.daysLabel(1, en), '1 day');
      expect(PackageTitle.daysLabel(2, en), '2 days');
      expect(PackageTitle.daysLabel(30, en), '30 days');
    });
  });

  group('data amounts', () {
    String? data(num? gb, int? mb, [String type = 'data']) =>
        PackageTitle.dataLabel(type: type, dataGb: gb, dataMb: mb, locale: en);

    test('GB keeps up to 2 decimals and drops trailing zeros', () {
      expect(data(1.5, 1536), '1.5 GB');
      expect(data(1.25, 1280), '1.25 GB');
      expect(data(10, 10240), '10 GB');
      expect(data(1, 1024), '1 GB');
    });

    test('MB comes from data_mb, or from data_gb when data_mb is missing', () {
      expect(data(0.49, 500), '500 MB');
      expect(data(0.5, null), '512 MB');
    });

    test('GB comes from data_mb when data_gb is missing', () {
      expect(data(null, 3072), '3 GB');
    });

    test('a data package with no amount has no data part', () {
      expect(data(null, null), isNull);
      expect(
        title(dataGb: null, dataMb: null),
        isolatedTitle('تركيا • 7 أيام'),
      );
    });

    test('unlimited ignores any data fields', () {
      expect(data(5, 5120, 'unlimited'), 'Unlimited');
    });
  });

  group('fallbacks', () {
    test('no destination → the API name', () {
      expect(title(destination: null), 'Turkey 5GB 7 Days');
      expect(title(destination: '  '), 'Turkey 5GB 7 Days');
      expect(title(destination: null, locale: en), 'Turkey 5GB 7 Days');
    });

    test('no days → the days part is left out', () {
      expect(title(days: null), isolatedTitle('تركيا • 5 GB'));
    });
  });

  test('digits are Western in Arabic', () {
    final arabicIndic = RegExp('[\u0660-\u0669\u06F0-\u06F9]');
    for (final days in [3, 11, 30]) {
      expect(title(days: days), isNot(contains(arabicIndic)));
    }
  });

  group('directional isolates', () {
    test('each part is isolated, so Arabic keeps "3 GB" and "15 يوم"', () {
      expect(
        title(dataGb: 3, dataMb: 3072, days: 15),
        '$kFsiتركيا$kPdi • ${kLri}3 GB$kPdi • ${kFsi}15 يوم$kPdi',
      );
    });

    test('"Unlimited" takes its own direction', () {
      expect(
        title(type: 'unlimited', dataGb: null, dataMb: null),
        '$kFsiتركيا$kPdi • $kFsiغير محدودة$kPdi • ${kFsi}7 أيام$kPdi',
      );
    });

    test('without the marks the title is the plain text', () {
      expect(stripBidiMarks(title()), 'تركيا • 5 GB • 7 أيام');
    });

    test('joinParts isolates a plan without a destination', () {
      expect(
        PackageTitle.joinParts(data: '5 GB', days: '30 يوم'),
        '${kLri}5 GB$kPdi • ${kFsi}30 يوم$kPdi',
      );
      expect(PackageTitle.joinParts(), '');
    });
  });
}
