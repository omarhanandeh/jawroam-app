// Golden (screenshot) tests of whole screens at a phone size (TASKS.md,
// Definition of done #9). The images live in `test/goldens/`; regenerate
// them with `flutter test --update-goldens <file>`.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

/// The phone the screens are drawn on: 390×844 points (iPhone 15), at 2×,
/// the scale of the Stitch frames (780 px wide).
const Size goldenPhoneSize = Size(390, 844);
const double goldenPixelRatio = 2;

/// The two languages every screen is checked in.
const List<Locale> goldenLocales = [Locale('ar'), Locale('en')];

bool _fontsLoaded = false;

/// Loads every font in the app's font manifest (IBM Plex and the icon
/// fonts), so goldens show real text instead of the test font's boxes.
Future<void> loadGoldenFonts() async {
  if (_fontsLoaded) return;
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  _fontsLoaded = true;
}

/// Sets the test view to [goldenPhoneSize] and resets it after the test.
void useGoldenPhone(WidgetTester tester) {
  tester.view.physicalSize = goldenPhoneSize * goldenPixelRatio;
  tester.view.devicePixelRatio = goldenPixelRatio;
  addTearDown(tester.view.reset);
}

/// [screen] in a themed, localised app in [locale]. [wrap] adds anything
/// that must sit above the `MaterialApp`, such as a `ProviderScope`.
Widget goldenApp(
  Widget screen, {
  required Locale locale,
  Widget Function(Widget app)? wrap,
}) {
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: locale,
    theme: AppTheme.light(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: screen,
  );
  return wrap == null ? app : wrap(app);
}

/// Pumps until SVGs and images have decoded: their loading runs outside
/// the fake clock.
Future<void> pumpUntilPainted(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

/// The golden path for [name] in [locale], relative to a test file in
/// `test/features/<feature>/presentation/`.
String goldenFile(String name, Locale locale) =>
    '../../../goldens/${name}_${locale.languageCode}.png';
