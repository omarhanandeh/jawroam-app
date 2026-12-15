import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers with the queued results, in order.
class FakeAppConfigRepository implements AppConfigRepository {
  final List<Object> results = [];
  int calls = 0;

  @override
  Future<RemoteAppConfig> fetch() async {
    calls++;
    final next = results.removeAt(0);
    if (next is RemoteAppConfig) return next;
    throw next;
  }
}

const _cardOn = RemoteAppConfig(features: FeatureFlags(cardPayment: true));
const _savedOn = RemoteAppConfig(features: FeatureFlags(savedCards: true));
const _failure = ApiException(errorCode: ApiErrorCode.networkError);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAppConfigRepository repo;
  late ProviderContainer c;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = FakeAppConfigRepository();
    c = ProviderContainer(
      overrides: [
        appConfigRepositoryProvider.overrideWithValue(repo),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(c.dispose);
  });

  RemoteAppConfigNotifier notifier() =>
      c.read(remoteAppConfigProvider.notifier);

  test('starts with the defaults', () {
    expect(c.read(remoteAppConfigProvider), RemoteAppConfig.defaults);
    expect(repo.calls, 0);
  });

  test('load keeps the fetched config', () async {
    repo.results.add(_cardOn);
    expect(await notifier().load(), _cardOn);
    expect(c.read(remoteAppConfigProvider), _cardOn);
  });

  test('a failed load falls back to the defaults', () async {
    repo.results.add(_failure);
    expect(await notifier().load(), RemoteAppConfig.defaults);
    expect(c.read(remoteAppConfigProvider).features.cardPayment, isFalse);
  });

  test('a failed reload keeps the last loaded config', () async {
    repo.results.addAll([_cardOn, StateError('boom')]);
    await notifier().load();
    expect(await notifier().load(), _cardOn);
  });

  test('reloads after a language switch, once loaded', () async {
    // Before the first load: no reload.
    await c.read(localeProvider.notifier).setLocale(const Locale('en'));
    expect(repo.calls, 0);

    repo.results.addAll([_cardOn, _savedOn]);
    await notifier().load();
    await c.read(localeProvider.notifier).setLocale(const Locale('ar'));
    await Future<void>.delayed(Duration.zero);

    expect(repo.calls, 2);
    expect(c.read(remoteAppConfigProvider), _savedOn);
  });

  test('the mock repository is used in mock mode', () async {
    // The mock answers in the app's language, which is a saved preference.
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(
      container.read(appConfigRepositoryProvider),
      isA<MockAppConfigRepository>(),
    );
    final config = await container
        .read(remoteAppConfigProvider.notifier)
        .load();
    expect(config.links.devicesUrl, 'https://jawroam.com/ar/devices');
  });
}
