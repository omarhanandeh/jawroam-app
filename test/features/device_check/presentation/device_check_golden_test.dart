// Golden images of the native device check in Arabic and English at
// 390×844, on the mock API: 09 for a matched phone (an iPhone 15 Pro, Stitch
// `1980073d`), 09 for a phone that matches nothing (the neutral card), and
// the result sheets 09.1 supported (`16fb5b60`), 09.2 not supported
// (`17327286`) and 09.3 varies (`e0fd0bba`); and a phone whose check says
// varies (its card with "ليش؟", no badge) with the 09.3 sheet "ليش؟" opens.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';
import '../../../helpers/varies_devices_repository.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

const _iphone = ClientInfo(
  platform: 'ios',
  appVersion: '1.0.0',
  deviceModel: 'iPhone16,1',
);

/// A Galaxy S23 sold in the US: the check answers varies.
const _usPhone = ClientInfo(
  platform: 'android',
  appVersion: '1.0.0',
  deviceModel: 'SM-S911U',
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(
    WidgetTester tester,
    Locale locale, {
    ClientInfo client = _iphone,
    bool varies = false,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      client: client,
      config: _config,
      overrides: [
        if (varies)
          devicesRepositoryProvider.overrideWith(
            (ref) => VariesDevicesRepository(
              MockDevicesRepository(ref.watch(mockFixturesProvider)),
              note: locale.languageCode == 'en'
                  ? 'eSIM support on this version depends on the country '
                        'the phone was sold in.'
                  : variesNote,
            ),
          ),
      ],
    );
    await app.go(AppRoutes.deviceCheck);
    await pumpUntilPainted(tester);
  }

  Future<void> sheet(WidgetTester tester, String deviceId) async {
    final row = find.byKey(ValueKey('device-$deviceId'));
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('device-check-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('09 matched phone, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check', locale)),
      );
    });

    testWidgets('09 unmatched phone, $lang', (tester) async {
      await open(tester, locale, client: testAppClient);
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check_unknown', locale)),
      );
    });

    testWidgets('09 phone whose check says varies, $lang', (tester) async {
      await open(tester, locale, client: _usPhone, varies: true);
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check_varies', locale)),
      );
    });

    testWidgets('09.3 sheet from "ليش؟" on this phone, $lang', (tester) async {
      await open(tester, locale, client: _usPhone, varies: true);
      await tester.tap(find.byKey(const ValueKey('current-device-why')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('09.3_this_phone_varies_sheet', locale)),
      );
    });

    testWidgets('09 lower part (brands and the *#06# card), $lang', (
      tester,
    ) async {
      await open(tester, locale);
      await tester.drag(
        find.byKey(const ValueKey('device-check-list')),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(DeviceCheckPage),
        matchesGoldenFile(goldenFile('09_device_check_bottom', locale)),
      );
    });

    testWidgets('09.1 supported sheet, $lang', (tester) async {
      await open(tester, locale);
      await sheet(tester, 'samsung-galaxy-s23');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('09.1_device_supported_sheet', locale)),
      );
    });

    testWidgets('09.2 not supported sheet, $lang', (tester) async {
      await open(tester, locale);
      await tester.tap(find.byKey(const ValueKey('brand-samsung')));
      await tester.pumpAndSettle();
      await sheet(tester, 'samsung-galaxy-a14');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          goldenFile('09.2_device_not_supported_sheet', locale),
        ),
      );
    });

    testWidgets('09.3 varies sheet, $lang', (tester) async {
      await open(tester, locale);
      await sheet(tester, 'honor-x9d');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('09.3_device_varies_sheet', locale)),
      );
    });
  }
}
