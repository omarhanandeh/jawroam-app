// Golden images of a country's packages, in Arabic and English, at 390×844
// with the tab bar: 02 with a supported phone (top and scrolled to the
// bottom), 02a (compat unknown) and 02b (not supported). Compared with the
// Stitch frames "باقات تركيا" `52a5384c`, `3dd0d92d` and `5a83e53d`.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/app_shell.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/hero_strip.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

/// The Stitch 02 photo (Istanbul at dusk).
final _photo = File('test/fixtures/hero_photo.jpg').readAsBytesSync();

/// The Turkey flag from Stitch 02.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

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

  Future<void> open(
    WidgetTester tester,
    Locale locale,
    CompatState compat,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: config,
      overrides: [compatStateProvider.overrideWithValue(compat)],
    );
    // After the app's stubs, so the page gets the photo and the real flag.
    heroImageProvider = (_) => MemoryImage(_photo);
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    await app.go('/store/country/turkey');
    await pumpUntilPainted(tester);
    // The photo fades in.
    await tester.pumpAndSettle();
  }

  const supported = CompatState(
    status: CompatStatus.supported,
    deviceName: 'iPhone 15 Pro',
  );
  const unsupported = CompatState(
    status: CompatStatus.unsupported,
    deviceName: 'Galaxy A14',
  );

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('02 country packages, $lang', (tester) async {
      await open(tester, locale, supported);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('02_country_packages', locale)),
      );
    });

    testWidgets('02 scrolled to the bottom, $lang', (tester) async {
      await open(tester, locale, supported);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('02_country_packages_bottom', locale)),
      );
    });

    testWidgets('02a compat unknown, $lang', (tester) async {
      await open(tester, locale, CompatState.unknown);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('02a_compat_unknown', locale)),
      );
    });

    testWidgets('02b not supported, $lang', (tester) async {
      await open(tester, locale, unsupported);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('02b_not_supported', locale)),
      );
    });
  }
}
