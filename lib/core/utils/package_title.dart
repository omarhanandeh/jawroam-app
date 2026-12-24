// The localised package title built by the app (TASKS.md "Package titles").
//
// The API sends no Arabic package name (API.md §2.3), so the title is built
// from the destination name, the data amount and the days:
//   تركيا • 5 GB • 7 أيام   /   Turkey • 5 GB • 7 days
//   تركيا • 500 MB • 7 أيام /   Turkey • 500 MB • 7 days
//   تركيا • غير محدودة • 7 أيام / Turkey • Unlimited • 7 days

import 'dart:ui' show Locale;

import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'bidi.dart';

/// Builds package titles and their parts.
///
/// Takes the raw `Package` fields so it works before the models exist; the
/// models (T-1.1, T-3.1) call it with their own fields.
abstract final class PackageTitle {
  /// The `Package.type` of an unlimited package.
  static const String typeUnlimited = 'unlimited';

  // Up to 2 decimals, as `data_gb` is rounded to 2 decimals by the API.
  static final NumberFormat _gb = NumberFormat('#,##0.##', 'en');
  static final NumberFormat _mb = NumberFormat('#,##0', 'en');

  /// The full title: "destination • data • days".
  ///
  /// [destinationName] is `Destination.name` on package pages, or
  /// `order.package.destination.name` on orders, already localised by the
  /// API. When it's `null` or empty, the API's [name] is returned as is.
  ///
  /// A part that can't be built (no data amount on a data package, or no
  /// [days]) is left out rather than shown empty.
  ///
  /// Each part sits in its own directional isolate ([joinParts]), so in
  /// Arabic "3 GB" and "15 يوم" keep their own order: without them the bidi
  /// algorithm joins "GB • 15" into one left-to-right run and the title
  /// reads "تركيا • 3 15 • GB يوم". The marks are invisible, and apps that
  /// receive the text (WhatsApp) lay it out the same way.
  static String build({
    required String? destinationName,
    required String type,
    required num? dataGb,
    required int? dataMb,
    required int? days,
    required String name,
    required Locale locale,
  }) {
    final destination = destinationName?.trim() ?? '';
    if (destination.isEmpty) return name;

    final l10n = lookupAppLocalizations(locale);
    final data = dataLabel(
      type: type,
      dataGb: dataGb,
      dataMb: dataMb,
      locale: locale,
    );
    final daysText = days == null ? null : l10n.packageDays(days);

    if (data != null && daysText != null) {
      return l10n.packageTitle(
        autoIsolate(destination),
        isolateData(data),
        autoIsolate(daysText),
      );
    }
    return joinParts(destination: destination, data: data, days: daysText);
  }

  /// The parts that are there, joined with " • ", each in its own isolate
  /// (see [build]): [destination] and [days] by their first letter, [data]
  /// with [isolateData].
  static String joinParts({String? destination, String? data, String? days}) {
    return [
      if (destination != null) autoIsolate(destination),
      if (data != null) isolateData(data),
      if (days != null) autoIsolate(days),
    ].join(' • ');
  }

  /// A [dataLabel] value in an isolate: left-to-right for an amount
  /// ("3 GB", "500 MB"), by its first letter for "غير محدودة" / "Unlimited".
  static String isolateData(String data) =>
      RegExp(r'^\s*\d').hasMatch(data) ? ltrIsolate(data) : autoIsolate(data);

  /// The data part: "5 GB", "1.5 GB", "500 MB", or "غير محدودة" /
  /// "Unlimited". `null` for a data package with no amount.
  ///
  /// MB is used when `data_gb < 1` (API.md §2.3), from `data_mb`, or from
  /// `data_gb` when `data_mb` is missing.
  static String? dataLabel({
    required String type,
    required num? dataGb,
    required int? dataMb,
    required Locale locale,
  }) {
    final l10n = lookupAppLocalizations(locale);
    if (type == typeUnlimited) return l10n.dataUnlimited;

    final gb = dataGb ?? (dataMb == null ? null : dataMb / 1024);
    if (gb == null) return null;
    if (gb >= 1) return l10n.dataGb(_gb.format(gb));

    final mb = dataMb ?? (gb * 1024).round();
    return l10n.dataMb(_mb.format(mb));
  }

  /// The days part: "7 أيام" / "7 days", with the Arabic plural forms.
  static String daysLabel(int days, Locale locale) {
    return lookupAppLocalizations(locale).packageDays(days);
  }
}
