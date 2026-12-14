import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/dio_client_test.dart' show FakeAdapter, testClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> start([
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clientInfoProvider.overrideWithValue(testClient),
        appConfigProvider.overrideWithValue(
          AppConfig.fromValues(
            useMockApi: 'false',
            apiBaseUrl: 'https://api.test',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('defaults to Arabic', () async {
    final container = await start();
    expect(container.read(localeProvider), const Locale('ar'));
  });

  test('reads the saved language', () async {
    final container = await start({LocaleNotifier.key: 'en'});
    expect(container.read(localeProvider), const Locale('en'));
  });

  test('an unsupported saved value falls back to Arabic', () async {
    final container = await start({LocaleNotifier.key: 'fr'});
    expect(container.read(localeProvider), const Locale('ar'));
  });

  test('setLocale switches at once and survives a restart', () async {
    final container = await start();
    final done = container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en'));
    expect(container.read(localeProvider), const Locale('en'));
    await done;

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocaleNotifier.key), 'en');

    // A new container reads the same preferences, like an app restart.
    final restarted = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restarted.dispose);
    expect(restarted.read(localeProvider), const Locale('en'));
  });

  test('setLocale keeps the region-free locale', () async {
    final container = await start();
    await container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en', 'US'));
    expect(container.read(localeProvider), const Locale('en'));
  });

  test('setLocale rejects an unsupported language', () async {
    final container = await start();
    expect(
      () =>
          container.read(localeProvider.notifier).setLocale(const Locale('fr')),
      throwsArgumentError,
    );
    expect(container.read(localeProvider), const Locale('ar'));
  });

  test('Accept-Language follows the current language', () async {
    final container = await start();
    final adapter = FakeAdapter();
    final dio = container.read(dioProvider)..httpClientAdapter = adapter;

    adapter.reply(200, {'status': true, 'message': 'OK', 'data': null});
    await dio.get<Object?>('/app-config');
    expect(adapter.requests.last.headers['Accept-Language'], 'ar');

    await container.read(localeProvider.notifier).setLocale(const Locale('en'));
    adapter.reply(200, {'status': true, 'message': 'OK', 'data': null});
    await dio.get<Object?>('/app-config');
    expect(adapter.requests.last.headers['Accept-Language'], 'en');

    // The client isn't rebuilt: the header is read per request.
    expect(container.read(dioProvider), same(dio));
  });
}
