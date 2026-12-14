import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jawroam_app/core/utils/formatters.dart';

void main() {
  const ar = Locale('ar');
  const en = Locale('en');
  final arabicIndic = RegExp('[\u0660-\u0669\u06F0-\u06F9]');

  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('toWesternDigits', () {
    test('converts Arabic-Indic and Extended Arabic-Indic digits', () {
      expect(
        toWesternDigits(
          '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669',
        ),
        '0123456789',
      );
      expect(
        toWesternDigits(
          '\u06F0\u06F1\u06F2\u06F3\u06F4\u06F5\u06F6\u06F7\u06F8\u06F9',
        ),
        '0123456789',
      );
      expect(
        toWesternDigits('\u0663 ديسمبر \u0662\u0660\u0662\u0666'),
        '3 ديسمبر 2026',
      );
      expect(toWesternDigits('JR-94821'), 'JR-94821');
    });
  });

  group('formatMoney', () {
    test('JOD in Arabic and English, two decimals', () {
      expect(formatMoney(9.5, 'JOD', ar), '9.50 د.أ');
      expect(formatMoney(9.5, 'JOD', en), '9.50 JOD');
      expect(formatMoney(6.5, 'JOD', ar), '6.50 د.أ');
      expect(formatMoney(14, 'JOD', en), '14.00 JOD');
    });

    test('zero', () {
      expect(formatMoney(0, 'JOD', ar), '0.00 د.أ');
      expect(formatMoney(0, 'JOD', en), '0.00 JOD');
    });

    test('rounds to two decimals and groups thousands', () {
      expect(formatMoney(5.199, 'JOD', en), '5.20 JOD');
      expect(formatMoney(1250, 'JOD', en), '1,250.00 JOD');
    });

    test('isolateNumber wraps only the number in an LTR isolate', () {
      expect(
        formatMoney(6.5, 'JOD', ar, isolateNumber: true),
        '\u20666.50\u2069 د.أ',
      );
      expect(
        formatMoney(1.3, 'JOD', ar, negative: true, isolateNumber: true),
        '\u2066-1.30\u2069 د.أ',
      );
    });

    test('discount lines are negative', () {
      expect(formatMoney(1.3, 'JOD', ar, negative: true), '-1.30 د.أ');
      expect(formatMoney(-1.3, 'JOD', en, negative: true), '-1.30 JOD');
    });

    test(
      'currency code is case-insensitive; other currencies show the code',
      () {
        expect(formatMoney(9.5, 'jod', ar), '9.50 د.أ');
        expect(formatMoney(9.5, 'USD', ar), '9.50 USD');
      },
    );

    test('Arabic output has Western digits', () {
      expect(formatMoney(1234.5, 'JOD', ar), isNot(contains(arabicIndic)));
    });
  });

  group('formatBytes', () {
    const mb = 1024 * 1024;
    const gb = 1024 * mb;

    test('1 GB and above: one decimal, dropped when 0', () {
      expect(formatBytes(5 * gb), '5 GB');
      expect(formatBytes(1288490188), '1.2 GB'); // 1.2 GB
      expect(formatBytes(4080218932), '3.8 GB');
      expect(formatBytes(gb), '1 GB');
    });

    test('under 1 GB: whole MB', () {
      expect(formatBytes(850 * mb), '850 MB');
      expect(formatBytes(500 * mb), '500 MB');
      expect(formatBytes(1 * mb), '1 MB');
    });

    test('just under 1 GB rounds up to 1 GB, not 1024 MB', () {
      expect(formatBytes(gb - 1), '1 GB');
    });

    test('under 1 MB: whole KB, at least 1 KB', () {
      expect(formatBytes(512 * 1024), '512 KB');
      expect(formatBytes(10), '1 KB');
    });

    test('zero', () {
      expect(formatBytes(0), '0 MB');
      expect(formatBytes(-5), '0 MB');
    });
  });

  group('formatDataTotal', () {
    test('unlimited (null total) shows the label', () {
      expect(formatDataTotal(null, ar), 'غير محدودة');
      expect(formatDataTotal(null, en), 'Unlimited');
    });

    test('a total is formatted as bytes', () {
      expect(formatDataTotal(5368709120, ar), '5 GB');
      expect(formatDataTotal(500 * 1024 * 1024, en), '500 MB');
      expect(formatDataTotal(0, en), '0 MB');
    });
  });

  group('formatDate and formatDateTime', () {
    final date = DateTime(2026, 12, 3, 9, 30);

    test('Arabic month names with Western digits', () {
      expect(formatDate(date, ar), '3 ديسمبر 2026');
      expect(formatDate(date, ar), isNot(contains(arabicIndic)));
    });

    test('English', () {
      expect(formatDate(date, en), '3 December 2026');
    });

    test('date and time on the 24-hour clock', () {
      expect(formatDateTime(date, ar), '3 ديسمبر 2026، 09:30');
      expect(formatDateTime(date, en), '3 December 2026, 09:30');
    });

    test('UTC timestamps from the API are shown in local time', () {
      final utc = DateTime.parse('2026-12-11T09:30:00+00:00');
      expect(formatDate(utc, en), formatDate(utc.toLocal(), en));
    });
  });

  group('daysLeft', () {
    final now = DateTime.utc(2026, 12, 10, 12);

    test('rounds partial days up', () {
      expect(daysLeft(now.add(const Duration(days: 9)), now: now), 9);
      expect(daysLeft(now.add(const Duration(days: 8, hours: 1)), now: now), 9);
      expect(daysLeft(now.add(const Duration(minutes: 1)), now: now), 1);
    });

    test('zero once expired', () {
      expect(daysLeft(now, now: now), 0);
      expect(daysLeft(now.subtract(const Duration(days: 2)), now: now), 0);
    });
  });

  group('formatDaysLeft', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    String ar0(int days) =>
        formatDaysLeft(now.add(Duration(days: days)), ar, now: now);
    String en0(int days) =>
        formatDaysLeft(now.add(Duration(days: days)), en, now: now);

    test('Arabic plural forms, as in Stitch 11.1.1c', () {
      expect(ar0(0), 'انتهت مدة الباقة');
      expect(ar0(1), 'متبقي يوم واحد على انتهاء الباقة');
      expect(ar0(2), 'متبقي يومين على انتهاء الباقة');
      expect(ar0(3), 'متبقي 3 أيام على انتهاء الباقة');
      expect(ar0(9), 'متبقي 9 أيام على انتهاء الباقة');
      expect(ar0(11), 'متبقي 11 يوم على انتهاء الباقة');
      expect(ar0(30), 'متبقي 30 يوم على انتهاء الباقة');
      expect(ar0(100), 'متبقي 100 يوم على انتهاء الباقة');
    });

    test('English', () {
      expect(en0(0), 'Plan expired');
      expect(en0(1), '1 day left on your plan');
      expect(en0(9), '9 days left on your plan');
    });

    test('Arabic output has Western digits', () {
      for (final days in [3, 11, 30]) {
        expect(ar0(days), isNot(contains(arabicIndic)));
      }
    });
  });
}
