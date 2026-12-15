// Golden images of All destinations (01.1), in Arabic and English, at
// 390×844 with the tab bar: the Countries list, and a search with no
// results. Compared with the Stitch frame "01.1 - All Destinations"
// (`d9680c72`).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/app_shell.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

void main() {
  late RemoteAppConfig config;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
    config = await MockFixtures().data(
      'app_config.json',
      RemoteAppConfig.fromJson,
    );
  });

  Future<void> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: config);
    await app.go('/store/destinations?tab=countries');
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    testWidgets('01.1 all destinations, ${locale.languageCode}', (
      tester,
    ) async {
      await open(tester, locale);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01.1_all_destinations', locale)),
      );
    });

    testWidgets('01.1 no results, ${locale.languageCode}', (tester) async {
      await open(tester, locale);
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      // Hide the keyboard focus ring and cursor, as in the frame.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01.1_no_results', locale)),
      );
    });
  }
}
