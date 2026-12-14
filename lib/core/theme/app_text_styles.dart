// Typography tokens from docs/PLAN.md §2.2.

import 'package:flutter/material.dart';

/// Font family names, as registered in `pubspec.yaml`, and the choice of
/// family per locale.
abstract final class AppFonts {
  /// IBM Plex Sans Arabic.
  static const String arabic = 'IBM Plex Sans Arabic';

  /// IBM Plex Sans.
  static const String latin = 'IBM Plex Sans';

  /// The main family for [locale]: [arabic] for Arabic, [latin] otherwise.
  static String familyFor(Locale locale) =>
      locale.languageCode == 'ar' ? arabic : latin;

  /// The fallback families for [locale]: the other family.
  static List<String> fallbackFor(Locale locale) =>
      locale.languageCode == 'ar' ? const [latin] : const [arabic];
}

/// The type scale.
///
/// Font family and color are left unset: the theme sets them per locale, and
/// a `Text` using one of these styles inherits them from the theme.
abstract final class AppTextStyles {
  static TextStyle _style(double size, double lineHeight, FontWeight weight) {
    return TextStyle(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  /// 32/38 bold. Maps to `displaySmall`.
  static final TextStyle metricDisplay = _style(32, 38, FontWeight.w700);

  /// 28/36 bold. Maps to `headlineLarge`.
  static final TextStyle headlineXl = _style(28, 36, FontWeight.w700);

  /// 22/30 bold. Maps to `headlineMedium`.
  static final TextStyle headlineLg = _style(22, 30, FontWeight.w700);

  /// 18/26 semibold. Maps to `titleLarge` (app-bar and sheet titles).
  static final TextStyle headlineMd = _style(18, 26, FontWeight.w600);

  /// 16/24 regular. Maps to `bodyLarge`.
  static final TextStyle bodyLg = _style(16, 24, FontWeight.w400);

  /// 14/20 regular. Maps to `bodyMedium`.
  static final TextStyle bodyMd = _style(14, 20, FontWeight.w400);

  /// 14/20 semibold. Maps to `labelLarge` (buttons, field labels).
  static final TextStyle labelLg = _style(14, 20, FontWeight.w600);

  /// 12/16 semibold. Maps to `labelMedium` (chips, badges).
  static final TextStyle labelMd = _style(12, 16, FontWeight.w600);

  /// 10/14 medium. Maps to `labelSmall` (tab labels, footnotes).
  static final TextStyle labelSm = _style(10, 14, FontWeight.w500);

  /// The [TextTheme] built from this scale for [locale], with every text in
  /// [color].
  static TextTheme textTheme(Locale locale, Color color) {
    return TextTheme(
      displaySmall: metricDisplay,
      headlineLarge: headlineXl,
      headlineMedium: headlineLg,
      titleLarge: headlineMd,
      bodyLarge: bodyLg,
      bodyMedium: bodyMd,
      labelLarge: labelLg,
      labelMedium: labelMd,
      labelSmall: labelSm,
    ).apply(
      fontFamily: AppFonts.familyFor(locale),
      fontFamilyFallback: AppFonts.fallbackFor(locale),
      bodyColor: color,
      displayColor: color,
    );
  }
}
