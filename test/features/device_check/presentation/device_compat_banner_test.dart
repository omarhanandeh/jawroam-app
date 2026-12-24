import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';
import 'package:jawroam_app/features/device_check/presentation/widgets/device_compat_banner.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

Future<GoRouter> _pump(
  WidgetTester tester, {
  CompatState state = CompatState.unknown,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: DeviceCompatBanner(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.deviceCheck,
        builder: (_, _) => const Scaffold(body: Text('device check')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [compatStateProvider.overrideWithValue(state)],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        theme: AppTheme.light(const Locale('ar')),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pump();
  return router;
}

const _device = CatalogDevice(
  id: 'samsung-galaxy-s23',
  brandId: 'samsung',
  brandName: 'سامسونج',
  name: 'Galaxy S23',
  esim: DeviceEsim.supported,
);

void main() {
  group('CompatState.fromCheck', () {
    DeviceCheckResult result(DeviceCheckStatus status) =>
        DeviceCheckResult(status: status, model: 'SM-S911B', device: _device);

    test('supported and unsupported name the device', () {
      expect(
        CompatState.fromCheck(result(DeviceCheckStatus.supported)),
        const CompatState(
          status: CompatStatus.supported,
          deviceName: 'Galaxy S23',
        ),
      );
      expect(
        CompatState.fromCheck(result(DeviceCheckStatus.unsupported)),
        const CompatState(
          status: CompatStatus.unsupported,
          deviceName: 'Galaxy S23',
        ),
      );
    });

    test('varies names the device; unknown and no answer are neutral', () {
      expect(
        CompatState.fromCheck(result(DeviceCheckStatus.varies)),
        const CompatState(
          status: CompatStatus.varies,
          deviceName: 'Galaxy S23',
        ),
      );
      expect(
        CompatState.fromCheck(DeviceCheckResult.unknown),
        CompatState.unknown,
      );
      expect(CompatState.fromCheck(null), CompatState.unknown);
    });
  });

  testWidgets('shows the unknown variant with its Check link', (tester) async {
    await _pump(tester);
    final banner = tester.widget<CompatBanner>(find.byType(CompatBanner));
    expect(banner.variant, CompatBannerVariant.unknown);
    expect(banner.onCheck, isNotNull);
    expect(find.text('هل جهازك بيدعم eSIM؟'), findsOneWidget);
    expect(find.text('افحص'), findsOneWidget);
  });

  testWidgets('tapping opens /device-check, and back returns', (tester) async {
    final router = await _pump(tester);
    await tester.tap(find.byType(CompatBanner));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.deviceCheck);
    expect(find.text('device check'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('maps every state to its variant', (tester) async {
    for (final (status, variant) in [
      (CompatStatus.supported, CompatBannerVariant.supported),
      (CompatStatus.unknown, CompatBannerVariant.unknown),
      (CompatStatus.unsupported, CompatBannerVariant.unsupported),
    ]) {
      await _pump(
        tester,
        state: CompatState(status: status, deviceName: 'Pixel 8'),
      );
      final banner = tester.widget<CompatBanner>(find.byType(CompatBanner));
      expect(banner.variant, variant);
      expect(banner.deviceName, 'Pixel 8');
      expect(banner.onCheck, isNotNull);
    }
  });
}
