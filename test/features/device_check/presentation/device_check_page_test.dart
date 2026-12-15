import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_web_engine.dart';
import '../../../helpers/test_app.dart';

const _withDevices = RemoteAppConfig(
  links: AppLinks(devicesUrl: 'https://jawroam.com/ar/devices'),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('deviceCheckUri', () {
    test('accepts http and https URLs with a host', () {
      expect(
        deviceCheckUri(' https://jawroam.com/ar/devices '),
        Uri.parse('https://jawroam.com/ar/devices'),
      );
      expect(deviceCheckUri('http://jawroam.com/d'), isNotNull);
    });

    test('rejects missing, relative and other schemes', () {
      for (final url in [
        null,
        '',
        '  ',
        '/ar/devices',
        'jawroam.com/devices',
        'javascript:alert(1)',
        'mailto:a@b.c',
        'https://',
      ]) {
        expect(deviceCheckUri(url), isNull, reason: url);
      }
    });
  });

  testWidgets('/device-check opens links.devices_url in the web view', (
    tester,
  ) async {
    final app = await pumpTestApp(tester, config: _withDevices);
    await app.go(AppRoutes.deviceCheck);
    expect(find.byType(DeviceCheckPage), findsOneWidget);
    expect(find.byType(AppWebViewPage), findsOneWidget);
    expect(find.text('فحص توافق الجهاز'), findsOneWidget);
    expect(FakeWebEngine.last.loads, [
      Uri.parse('https://jawroam.com/ar/devices'),
    ]);
  });

  testWidgets('the compat banner opens it, and close returns', (tester) async {
    final app = await pumpTestApp(tester, config: _withDevices);
    expect(app.location, AppRoutes.store);
    await tester.tap(find.byType(CompatBanner));
    await tester.pumpAndSettle();
    // Pushed over the Store (the location stays the Store's).
    expect(find.byType(AppWebViewPage), findsOneWidget);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(AppWebViewPage), findsNothing);
    expect(app.location, AppRoutes.store);
  });

  testWidgets('without devices_url it never opens', (tester) async {
    final app = await pumpTestApp(tester);
    await app.go(AppRoutes.deviceCheck);
    expect(app.location, AppRoutes.store);
    expect(find.byType(AppWebViewPage), findsNothing);
    expect(FakeWebEngine.all, isEmpty);
    // And the banner has no "Check" link.
    expect(
      tester.widget<CompatBanner>(find.byType(CompatBanner)).onCheck,
      isNull,
    );
  });

  testWidgets('follows the language: the page loads the new URL', (
    tester,
  ) async {
    // The mock answers app-config in the app's language, as the server.
    var lang = 'ar';
    final app = await pumpTestApp(
      tester,
      configRepository: MockAppConfigRepository(
        MockFixtures(languageCode: () => lang),
      ),
    );
    await app.go(AppRoutes.deviceCheck);
    final engine = FakeWebEngine.last;
    expect(engine.loads, [Uri.parse('https://jawroam.com/ar/devices')]);

    lang = 'en';
    await app.container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('Device check'), findsOneWidget);
    expect(FakeWebEngine.all, [engine], reason: 'the same page');
    expect(engine.loads.last, Uri.parse('https://jawroam.com/en/devices'));
  });
}
