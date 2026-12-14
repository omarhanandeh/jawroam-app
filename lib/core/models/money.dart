// A price (API.md §1.3): `{ "amount": 9.5, "currency": "JOD" }`.

import 'dart:ui' show Locale;

import '../utils/formatters.dart';

/// An amount of money. The app does all formatting (see [format]).
class Money {
  const Money(this.amount, this.currency);

  /// Parses `{amount, currency}`. `amount` is a JSON number; a numeric string
  /// is also accepted. Throws [FormatException] when either field is missing
  /// or invalid.
  factory Money.fromJson(Map<String, dynamic> json) {
    final amount = switch (json['amount']) {
      final num v => v,
      final String v => num.tryParse(v),
      _ => null,
    };
    final currency = json['currency'];
    if (amount == null || currency is! String || currency.isEmpty) {
      throw FormatException('Invalid money: $json');
    }
    return Money(amount, currency.toUpperCase());
  }

  /// Parses an optional price: `null` stays `null`.
  static Money? fromJsonOrNull(Object? json) {
    if (json == null) return null;
    if (json is! Map) throw FormatException('Invalid money: $json');
    return Money.fromJson(Map<String, dynamic>.from(json));
  }

  /// The amount, as sent by the API.
  final num amount;

  /// The ISO 4217 code, upper case. Always `JOD` in the MVP.
  final String currency;

  bool get isZero => amount == 0;

  /// Whether this is above 0, for example to show a discount line only when
  /// there's a discount.
  bool get isPositive => amount > 0;

  /// "9.50 د.أ" / "9.50 JOD". Set [negative] for a discount line
  /// ("-1.30 د.أ"), and [isolateNumber] to wrap the number in an LTR isolate
  /// (see [formatMoney]).
  String format(
    Locale locale, {
    bool negative = false,
    bool isolateNumber = false,
  }) => formatMoney(
    amount,
    currency,
    locale,
    negative: negative,
    isolateNumber: isolateNumber,
  );

  Map<String, dynamic> toJson() => {'amount': amount, 'currency': currency};

  @override
  bool operator ==(Object other) =>
      other is Money && other.amount == amount && other.currency == currency;

  @override
  int get hashCode => Object.hash(amount, currency);

  @override
  String toString() => 'Money($amount $currency)';
}
