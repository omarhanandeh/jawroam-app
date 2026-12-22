// Golden images of Splash (00) and update-required, in Arabic and English,
// at 390×844. Compared with the Stitch frame "شاشة البداية (داكن)", with the
// new brand logo in place of the frame's emblem and wordmark.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/brand/brand_assets.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:jawroam_app/features/splash/presentation/splash_screen.dart';
import 'package:jawroam_app/features/splash/presentation/update_required_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    // As in main(): Splash paints the preloaded logo pictures.
    await BrandPictures.preload();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final locale in goldenLocales) {
    testWidgets('00 splash, ${locale.languageCode}', (tester) async {
      useGoldenPhone(tester);
      await tester.pumpWidget(
        goldenApp(
          const SplashView(version: '1.0.0', animate: false),
          locale: locale,
        ),
      );
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(SplashView),
        matchesGoldenFile(goldenFile('00_splash', locale)),
      );
    });

    testWidgets('update required, ${locale.languageCode}', (tester) async {
      useGoldenPhone(tester);
      final container = ProviderContainer(
        overrides: [
          clientInfoProvider.overrideWithValue(testAppClient),
          appConfigRepositoryProvider.overrideWithValue(
            FixedAppConfigRepository(
              const RemoteAppConfig(
                storeUrls: PlatformValues(
                  android: 'https://play.google.com/store/apps/details',
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(remoteAppConfigProvider.notifier).load();

      await tester.pumpWidget(
        goldenApp(
          const UpdateRequiredPage(),
          locale: locale,
          wrap: (app) =>
              UncontrolledProviderScope(container: container, child: app),
        ),
      );
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(UpdateRequiredPage),
        matchesGoldenFile(goldenFile('update_required', locale)),
      );
    });
  }
}
