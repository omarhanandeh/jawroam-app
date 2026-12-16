// Tolerant readers for API JSON values, shared by the domain models.
//
// The API sends real JSON types (API.md §1.4), but these accept the common
// slips (numbers as strings, whole doubles for ints) and give `null` for
// anything else, so a model decides itself what is required.

import 'money.dart';

/// A string, or `null` when [value] isn't one.
String? readString(Object? value) => value is String ? value : null;

/// A non-empty string, or `null`.
String? readNonEmptyString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

/// An int from an int, a whole double or a numeric string, or `null`.
int? readInt(Object? value) => switch (value) {
  final int v => v,
  final double v when v == v.roundToDouble() => v.toInt(),
  final String v => int.tryParse(v),
  _ => null,
};

/// A number from a number or a numeric string, or `null`.
num? readNum(Object? value) => switch (value) {
  final num v => v,
  final String v => num.tryParse(v),
  _ => null,
};

/// `true` only for a real JSON `true`.
bool readBool(Object? value) => value == true;

/// An object as a `Map<String, dynamic>`, or `null` when [value] isn't one.
Map<String, dynamic>? readMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

/// A list of strings, skipping anything that isn't a string. `[]` when
/// [value] isn't a list.
List<String> readStringList(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String) item,
];

/// A price, or `null` when it's missing or invalid.
Money? readMoney(Object? value) {
  final map = readMap(value);
  if (map == null) return null;
  try {
    return Money.fromJson(map);
  } on FormatException {
    return null;
  }
}

/// A list of objects parsed with [parse]. Items that aren't objects, or that
/// [parse] rejects with a [FormatException] (or `null`), are skipped, so one
/// bad row never breaks a whole screen. `[]` when [value] isn't a list.
List<T> readList<T>(
  Object? value,
  T? Function(Map<String, dynamic> json) parse,
) {
  if (value is! List) return const [];
  final result = <T>[];
  for (final item in value) {
    final map = readMap(item);
    if (map == null) continue;
    try {
      final parsed = parse(map);
      if (parsed != null) result.add(parsed);
    } on FormatException {
      continue;
    }
  }
  return result;
}

/// An ISO 8601 timestamp (API.md §1.4), or `null` when it's missing or
/// invalid.
DateTime? readDateTime(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
