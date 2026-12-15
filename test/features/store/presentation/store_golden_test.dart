// Golden images of the Store (01) for a guest, in Arabic and English, at
// 390×844, with the tab bar. Compared with the Stitch frame "المتجر (تصميم
// مبسط)" (`e2adfe87`).
//
// Banner images don't load in tests, so the slides show their titles on the
// 01 backgrounds; flags are a plain two-stripe stand-in.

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

  for (final locale in goldenLocales) {
    testWidgets('01 store, ${locale.languageCode}', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
      useGoldenPhone(tester);
      await pumpTestApp(tester, config: config);
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01_store', locale)),
      );
    });
  }
}
