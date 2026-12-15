// Golden images of the device check (09) in Arabic and English at 390×844:
// loading (the progress bar at 40%) and the error with retry. Compared with
// the Stitch web view frames 10.4 `12934cbc` (bar and progress) and 10.4b
// `9fb3f443` (error); 09 has no MVP frame of its own.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_web_engine.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _withDevices = RemoteAppConfig(
  links: AppLinks(devicesUrl: 'https://jawroam.com/ar/devices'),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _withDevices);
    await app.go(AppRoutes.deviceCheck);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('09 loading, $lang', (tester) async {
      await open(tester, locale);
      FakeWebEngine.last.callbacks.onProgress(40);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check_loading', locale)),
      );
    });

    testWidgets('09 error (10.4b), $lang', (tester) async {
      await open(tester, locale);
      FakeWebEngine.last.callbacks.onError();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check_error', locale)),
      );
    });
  }
}
