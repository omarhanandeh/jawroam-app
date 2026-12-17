// Display formatting for money, data sizes, dates and "days left".
//
// Every output uses Western digits (0-9), in Arabic too. The functions return
// plain strings in logical order; wrap numbers, phones and codes with the
// helpers in `bidi.dart` when they sit inside RTL text.

import 'dart:ui' show Locale;

import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'bidi.dart';

/// Replaces Arabic-Indic (U+0660–U+0669) and Extended Arabic-Indic
/// (U+06F0–U+06F9) digits with Western digits (0-9). Other characters are
/// kept.
String toWesternDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

// Number patterns always use the `en` locale, so the digits and separators
// are Western whatever the app language.
final NumberFormat _money = NumberFormat('#,##0.00', 'en');
final NumberFormat _oneDecimal = NumberFormat('#,##0.#', 'en');
final NumberFormat _integer = NumberFormat('#,##0', 'en');

/// A price, `{amount, currency}` from API.md §1.3, as "9.50 د.أ" (ar) or
/// "9.50 JOD" (en). Two decimals, the symbol after the amount.
///
/// Set [negative] to show a discount as "-1.30 د.أ"; pass the discount as a
/// positive amount. A currency other than JOD shows its ISO code.
///
/// Set [isolateNumber] for text laid out in the paragraph's direction: the
/// number is wrapped in an LTR isolate, so in RTL it reads "6.50 د.أ" from
/// the right (as in Stitch) and a minus sign stays before the digits.
String formatMoney(
  num amount,
  String currency,
  Locale locale, {
  bool negative = false,
  bool isolateNumber = false,
}) {
  final value = negative ? -amount.abs() : amount;
  final number = _money.format(value);
  final shown = isolateNumber ? ltrIsolate(number) : number;
  return '$shown ${currencySymbol(currency, locale)}';
}

/// The symbol for [currency] in [locale]: "د.أ" / "JOD" for JOD, otherwise
/// the ISO code as sent by the API.
String currencySymbol(String currency, Locale locale) {
  if (currency.toUpperCase() == 'JOD') {
    return lookupAppLocalizations(locale).currencyJod;
  }
  return currency.toUpperCase();
}

const int _kb = 1024;
const int _mb = 1024 * 1024;
const int _gb = 1024 * 1024 * 1024;

/// A data size in bytes (base 1024, as the backend stores it), as
/// "2.1 GB", "5 GB", "850 MB" or "512 KB". Zero is "0 MB".
///
/// 1 GB and above use one decimal, dropped when it's 0. Under 1 GB uses whole
/// MB, and under 1 MB whole KB. The unit is Latin in both languages, as in
/// the designs. For a total that may be unlimited, use [formatDataTotal].
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  if (bytes >= _gb) return '${_oneDecimal.format(bytes / _gb)} GB';
  if (bytes >= _mb) {
    final mb = (bytes / _mb).round();
    // 1023.6 MB rounds to 1024 MB: show it as 1 GB instead.
    if (mb >= 1024) return '1 GB';
    return '${_integer.format(mb)} MB';
  }
  final kb = (bytes / _kb).round();
  return '${_integer.format(kb < 1 ? 1 : kb)} KB';
}

/// A plan's data total: [formatBytes] of [totalBytes], or the localised
/// "unlimited" label ("غير محدودة" / "Unlimited") when it's `null`, as
/// `usage.total_bytes` is for unlimited plans (API.md §2.4).
String formatDataTotal(int? totalBytes, Locale locale) {
  if (totalBytes == null) {
    return lookupAppLocalizations(locale).dataUnlimited;
  }
  return formatBytes(totalBytes);
}

/// A date as "3 ديسمبر 2026" (ar) or "3 December 2026" (en), in the
/// device's local time zone.
///
/// The date symbols for both languages are loaded by
/// `GlobalMaterialLocalizations`; tests call `initializeDateFormatting()`.
String formatDate(DateTime date, Locale locale) {
  final pattern = DateFormat('d MMMM y', locale.languageCode);
  return toWesternDigits(pattern.format(date.toLocal()));
}

/// A date and time as "3 ديسمبر 2026، 09:30" (ar) or "3 December 2026,
/// 09:30" (en), in local time and on the 24-hour clock.
String formatDateTime(DateTime date, Locale locale) {
  final local = date.toLocal();
  final separator = locale.languageCode == 'ar' ? '، ' : ', ';
  final time = DateFormat('HH:mm', 'en').format(local);
  return '${formatDate(local, locale)}$separator$time';
}

/// Whole days left until [expiresAt], rounded up: 1 minute left counts as
/// 1 day. 0 once it has passed. [now] defaults to the current time.
int daysLeft(DateTime expiresAt, {DateTime? now}) {
  final remaining = expiresAt.difference(now ?? DateTime.now());
  if (remaining <= Duration.zero) return 0;
  const secondsPerDay = 24 * 60 * 60;
  return (remaining.inSeconds / secondsPerDay).ceil();
}

/// "متبقي 9 أيام على انتهاء الباقة" (ar) or "9 days left on your plan" (en),
/// from [daysLeft], with the Arabic plural forms. 0 shows "plan expired".
String formatDaysLeft(DateTime expiresAt, Locale locale, {DateTime? now}) {
  final count = daysLeft(expiresAt, now: now);
  return toWesternDigits(lookupAppLocalizations(locale).daysLeft(count));
}

/// How long ago [time] was, for "last updated": "هلأ" / "just now" under a
/// minute, "قبل 10 دقائق" / "10 minutes ago" under an hour, "قبل 3 ساعات" /
/// "3 hours ago" under a day, and [formatDateTime] after that. A time in
/// the future (a skewed clock) reads as "just now". [now] defaults to the
/// current time.
String formatTimeAgo(DateTime time, Locale locale, {DateTime? now}) {
  final l10n = lookupAppLocalizations(locale);
  final ago = (now ?? DateTime.now()).difference(time);
  if (ago.inMinutes < 1) return l10n.relativeJustNow;
  if (ago.inHours < 1) {
    return toWesternDigits(l10n.relativeMinutesAgo(ago.inMinutes));
  }
  if (ago.inDays < 1) {
    return toWesternDigits(l10n.relativeHoursAgo(ago.inHours));
  }
  return formatDateTime(time, locale);
}
