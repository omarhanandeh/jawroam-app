import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/features/device_check/presentation/widgets/device_compat_banner.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

/// Serves [config] without loading anything.
class _FixedConfig extends RemoteAppConfigNotifier {
  _FixedConfig(this.config);

  final RemoteAppConfig config;

  @override
  RemoteAppConfig build() => config;
}

const _withDevices = RemoteAppConfig(
  links: AppLinks(devicesUrl: 'https://jawroam.com/ar/devices'),
);

Future<GoRouter> _pump(
  WidgetTester tester, {
  RemoteAppConfig config = _withDevices,
  CompatState? state,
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
      overrides: [
        remoteAppConfigProvider.overrideWith(() => _FixedConfig(config)),
        if (state != null) compatStateProvider.overrideWithValue(state),
      ],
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

void main() {
  test('the MVP always reports unknown', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(compatStateProvider), CompatState.unknown);
    expect(CompatState.unknown.status, CompatStatus.unknown);
  });

  testWidgets('shows the unknown variant', (tester) async {
    await _pump(tester);
    expect(
      tester.widget<CompatBanner>(find.byType(CompatBanner)).variant,
      CompatBannerVariant.unknown,
    );
    expect(find.text('هل جهازك بيدعم eSIM؟'), findsOneWidget);
  });

  testWidgets('tapping opens /device-check, and back returns', (tester) async {
    final router = await _pump(tester);
    await tester.tap(find.byType(CompatBanner));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.deviceCheck);
    expect(find.text('device check'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('without links.devices_url: no "Check" and nothing opens', (
    tester,
  ) async {
    final router = await _pump(tester, config: RemoteAppConfig.defaults);
    expect(find.text('افحص'), findsNothing);
    await tester.tap(find.byType(CompatBanner));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');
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
    }
  });
}
