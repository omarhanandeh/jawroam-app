// Golden images of the legal web views in Arabic and English at 390×844:
// Terms loading (10.4, the progress bar at 40% as in the frame), Privacy
// loaded (10.4a), and the error with retry (10.4b). Compared with the
// Stitch frames `12934cbc`, `3caf3ede` and `9fb3f443`. The page itself is
// the website's, so the fake web view leaves it blank.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/features/legal/presentation/legal_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_web_engine.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  legal: LegalInfo(
    termsUrl: 'https://jawroam.com/ar/terms',
    privacyUrl: 'https://jawroam.com/ar/privacy',
  ),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(WidgetTester tester, Locale locale, String doc) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _config);
    app.router.push('/legal/$doc');
    await tester.pumpAndSettle();
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.4 terms loading, $lang', (tester) async {
      await open(tester, locale, 'terms');
      FakeWebEngine.last.callbacks.onProgress(40);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LegalPage),
        matchesGoldenFile(goldenFile('10.4_legal_terms_loading', locale)),
      );
    });

    testWidgets('10.4a privacy loaded, $lang', (tester) async {
      await open(tester, locale, 'privacy');
      FakeWebEngine.last.callbacks.onLoaded();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LegalPage),
        matchesGoldenFile(goldenFile('10.4a_legal_privacy', locale)),
      );
    });

    testWidgets('10.4b error, $lang', (tester) async {
      await open(tester, locale, 'terms');
      FakeWebEngine.last.callbacks.onError();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LegalPage),
        matchesGoldenFile(goldenFile('10.4b_legal_error', locale)),
      );
    });
  }
}
