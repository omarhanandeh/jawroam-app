import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';

void main() {
  test('parses {amount, currency}', () {
    final m = Money.fromJson({'amount': 9.5, 'currency': 'JOD'});
    expect(m.amount, 9.5);
    expect(m.currency, 'JOD');
    expect(m, const Money(9.5, 'JOD'));
  });

  test('accepts an integer amount, a numeric string and a lower-case code', () {
    expect(Money.fromJson({'amount': 14, 'currency': 'JOD'}).amount, 14);
    expect(Money.fromJson({'amount': '6.50', 'currency': 'JOD'}).amount, 6.5);
    expect(Money.fromJson({'amount': 1, 'currency': 'jod'}).currency, 'JOD');
  });

  test('rejects a missing or invalid field', () {
    for (final json in <Map<String, dynamic>>[
      {'currency': 'JOD'},
      {'amount': 9.5},
      {'amount': 'abc', 'currency': 'JOD'},
      {'amount': 9.5, 'currency': ''},
      {'amount': null, 'currency': 'JOD'},
    ]) {
      expect(
        () => Money.fromJson(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });

  test('fromJsonOrNull keeps null and parses objects', () {
    expect(Money.fromJsonOrNull(null), isNull);
    expect(
      Money.fromJsonOrNull({'amount': 0, 'currency': 'JOD'}),
      const Money(0, 'JOD'),
    );
    expect(() => Money.fromJsonOrNull('9.50'), throwsFormatException);
  });

  test('zero and positive', () {
    expect(const Money(0, 'JOD').isZero, isTrue);
    expect(const Money(0, 'JOD').isPositive, isFalse);
    expect(const Money(1.3, 'JOD').isPositive, isTrue);
  });

  test('toJson round-trips', () {
    const m = Money(5.2, 'JOD');
    expect(m.toJson(), {'amount': 5.2, 'currency': 'JOD'});
    expect(Money.fromJson(m.toJson()), m);
  });

  test('format uses the shared formatter', () {
    const m = Money(6.5, 'JOD');
    expect(m.format(const Locale('ar')), '6.50 د.أ');
    expect(m.format(const Locale('en')), '6.50 JOD');
    expect(
      const Money(1.3, 'JOD').format(const Locale('ar'), negative: true),
      '-1.30 د.أ',
    );
  });

  test('equality and hashCode', () {
    expect(const Money(9.5, 'JOD'), const Money(9.5, 'JOD'));
    expect(const Money(9.5, 'JOD').hashCode, const Money(9.5, 'JOD').hashCode);
    expect(const Money(9.5, 'JOD'), isNot(const Money(9.5, 'USD')));
  });
}
