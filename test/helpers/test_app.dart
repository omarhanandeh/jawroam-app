// Pumps the whole app with in-memory storage and a fake app config.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/app/app.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_session_store.dart';

/// Always answers with [config].
class FixedAppConfigRepository implements AppConfigRepository {
  FixedAppConfigRepository([this.config = RemoteAppConfig.defaults]);

  RemoteAppConfig config;

  @override
  Future<RemoteAppConfig> fetch() async => config;
}

/// The running test app.
class TestApp {
  TestApp(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  /// The current location, such as `/store/country/turkey`.
  String get location =>
      router.routerDelegate.currentConfiguration.uri.toString();

  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// The device the test app runs as: Android, version 1.0.0.
const ClientInfo testAppClient = ClientInfo(
  platform: 'android',
  appVersion: '1.0.0',
  deviceModel: 'Pixel 8',
);

/// Starts the app (through Splash) and waits until it settles.
///
/// Call `SharedPreferences.setMockInitialValues` first to set saved values.
/// Each call is a fresh start, like an app restart; [store] keeps the
/// session across starts when passed again. [configRepository] replaces the
/// one answering [config]. With [settle] `false` it returns while Splash is
/// still showing (its loader never settles).
Future<TestApp> pumpTestApp(
  WidgetTester tester, {
  SessionStore? store,
  RemoteAppConfig config = RemoteAppConfig.defaults,
  ClientInfo client = testAppClient,
  AppConfigRepository? configRepository,
  bool settle = true,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      clientInfoProvider.overrideWithValue(client),
      sessionStoreProvider.overrideWithValue(store ?? MemorySessionStore()),
      appConfigRepositoryProvider.overrideWithValue(
        configRepository ?? FixedAppConfigRepository(config),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: container,
      child: const JawroamApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return TestApp(tester, container);
}
