import 'dart:async';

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

/// Answers when the test completes [answer].
class _SlowRepository implements AppConfigRepository {
  Completer<RemoteAppConfig> answer = Completer<RemoteAppConfig>();
  int calls = 0;

  @override
  Future<RemoteAppConfig> fetch() {
    calls++;
    return answer.future;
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

  group('until it has loaded', () {
    testWidgets('loadForSplash waits at most 5 s, and a late answer still '
        'applies', (tester) async {
      final slow = _SlowRepository();
      final container = ProviderContainer(
        overrides: [
          appConfigRepositoryProvider.overrideWithValue(slow),
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(remoteAppConfigProvider.notifier);

      RemoteAppConfig? result;
      unawaited(notifier.loadForSplash().then((c) => result = c));
      await tester.pump(const Duration(seconds: 4));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 1, milliseconds: 1));
      expect(result, RemoteAppConfig.defaults);
      expect(notifier.loaded, isFalse);

      // The request wasn't dropped: its answer arrives later.
      slow.answer.complete(_cardOn);
      await tester.pump();
      expect(container.read(remoteAppConfigProvider), _cardOn);
      expect(notifier.loaded, isTrue);
      expect(slow.calls, 1);
    });

    testWidgets('a failed load is tried again in the background until it '
        'works', (tester) async {
      repo.results.addAll([_failure, _failure, _failure, _cardOn]);
      await notifier().loadForSplash();
      expect(repo.calls, 1);
      expect(notifier().retryPending, isTrue);

      await tester.pump(const Duration(seconds: 5));
      expect(repo.calls, 2);
      await tester.pump(const Duration(seconds: 15));
      expect(repo.calls, 3);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(repo.calls, 4);
      expect(c.read(remoteAppConfigProvider), _cardOn);

      // Loaded: no more tries.
      expect(notifier().retryPending, isFalse);
      await tester.pump(const Duration(minutes: 10));
      expect(repo.calls, 4);
    });

    testWidgets('coming back to the foreground tries at once', (tester) async {
      repo.results.addAll([_failure, _cardOn]);
      await notifier().loadForSplash();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(repo.calls, 2);
      expect(c.read(remoteAppConfigProvider), _cardOn);

      // Once loaded, a resume doesn't fetch again.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.calls, 2);
    });

    testWidgets('a failed reload after a success is not retried', (
      tester,
    ) async {
      repo.results.addAll([_cardOn, _failure]);
      await notifier().load();
      await notifier().load();
      expect(notifier().retryPending, isFalse);
      expect(c.read(remoteAppConfigProvider), _cardOn);
    });

    testWidgets('one request at a time; a call during a load runs one more '
        'after it', (tester) async {
      final slow = _SlowRepository();
      final container = ProviderContainer(
        overrides: [
          appConfigRepositoryProvider.overrideWithValue(slow),
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(remoteAppConfigProvider.notifier);
      unawaited(notifier.load());
      unawaited(notifier.load());
      // The language changes while the first request is out.
      await container
          .read(localeProvider.notifier)
          .setLocale(const Locale('en'));
      await tester.pump();
      expect(slow.calls, 1);

      slow.answer.complete(_cardOn);
      slow.answer = Completer<RemoteAppConfig>()..complete(_savedOn);
      await tester.pump();
      await tester.pump();
      expect(slow.calls, 2);
      expect(container.read(remoteAppConfigProvider), _savedOn);
    });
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
