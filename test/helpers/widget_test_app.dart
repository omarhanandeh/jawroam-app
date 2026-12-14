// A minimal themed, localised app around one widget, for widget tests.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

/// Pumps [child] inside a `Scaffold` body (or as [bottomBar]) in [locale].
Future<void> pumpWidgetInApp(
  WidgetTester tester, {
  Widget? child,
  Widget? bottomBar,
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: AppTheme.light(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(child: child),
        bottomNavigationBar: bottomBar,
      ),
    ),
  );
  await tester.pump();
}
