import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/config/update_required_provider.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:jawroam_app/features/splash/presentation/splash_screen.dart';
import 'package:jawroam_app/features/splash/presentation/update_required_page.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

const _storeUrls = PlatformValues(
  ios: 'https://apps.apple.com/app/jawroam',
  android: 'https://play.google.com/store/apps/details?id=com.jawroam',
);

/// Answers when [completer] completes.
class _SlowConfig implements AppConfigRepository {
  final completer = Completer<RemoteAppConfig>();

  @override
  Future<RemoteAppConfig> fetch() => completer.future;
}

/// Fails [failures] times, then answers with a WhatsApp link.
class _FlakyConfig implements AppConfigRepository {
  _FlakyConfig({required this.failures});

  int failures;
  int calls = 0;

  @override
  Future<RemoteAppConfig> fetch() async {
    calls++;
    if (failures > 0) {
      failures--;
      throw const ApiException(errorCode: ApiErrorCode.networkError);
    }
    return const RemoteAppConfig(
      support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
    );
  }
}

class _FailingConfig implements AppConfigRepository {
  @override
  Future<RemoteAppConfig> fetch() async =>
      throw ApiException.serverError(statusCode: 500);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Splash', () {
    testWidgets('shows the splash while loading, then opens the Store', (
      tester,
    ) async {
      final repo = _SlowConfig();
      final app = await pumpTestApp(
        tester,
        configRepository: repo,
        settle: false,
      );
      await tester.pump();

      expect(find.byType(SplashView), findsOneWidget);
      expect(find.text('إنترنت معك وين ما تسافر'), findsOneWidget);
      expect(find.text('v1.0.0'), findsOneWidget);
      expect(app.location, startsWith('/splash'));

      repo.completer.complete(
        const RemoteAppConfig(features: FeatureFlags(cardPayment: true)),
      );
      await tester.pumpAndSettle();

      expect(app.location, '/store');
      expect(
        app.container.read(remoteAppConfigProvider).features.cardPayment,
        isTrue,
        reason: 'the config is loaded before routing',
      );
    });

    testWidgets('returns to from after loading', (tester) async {
      final app = await pumpTestApp(tester);
      await app.go('/splash?from=%2Fesims');
      expect(app.location, '/esims');
    });

    testWidgets('continues with the defaults when /app-config fails', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, configRepository: _FailingConfig());
      expect(app.location, '/store');
      expect(
        app.container.read(remoteAppConfigProvider),
        RemoteAppConfig.defaults,
      );
    });

    testWidgets('a config that never answers: the Store opens after 5 s, and '
        'the late answer turns its links and flags on', (tester) async {
      final repo = _SlowConfig();
      final app = await pumpTestApp(
        tester,
        configRepository: repo,
        settle: false,
      );
      await tester.pump(const Duration(seconds: 4));
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 1, milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(app.location, '/store');
      expect(
        app.container.read(remoteAppConfigProvider),
        RemoteAppConfig.defaults,
      );

      const late = RemoteAppConfig(
        features: FeatureFlags(notificationsInbox: true),
        support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
      );
      repo.completer.complete(late);
      await tester.pumpAndSettle();
      expect(app.container.read(remoteAppConfigProvider), late);
    });

    testWidgets('a failed config is tried again while the app is used', (
      tester,
    ) async {
      final repo = _FlakyConfig(failures: 2);
      final app = await pumpTestApp(tester, configRepository: repo);
      expect(app.location, '/store');
      expect(repo.calls, 1);
      await tester.pump(const Duration(seconds: 5));
      expect(repo.calls, 2);
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(repo.calls, 3);
      expect(
        app.container.read(remoteAppConfigProvider).support.whatsappUrl,
        'https://wa.me/962790000000',
      );
    });

    testWidgets('a late config below min_app_version still shows '
        'update-required', (tester) async {
      final repo = _SlowConfig();
      final app = await pumpTestApp(
        tester,
        configRepository: repo,
        settle: false,
      );
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(app.location, '/store');

      repo.completer.complete(
        const RemoteAppConfig(
          minAppVersion: PlatformValues(ios: '1.0.0', android: '1.2.0'),
          storeUrls: _storeUrls,
        ),
      );
      await tester.pumpAndSettle();
      expect(app.location, '/update-required');
      expect(find.byType(UpdateRequiredPage), findsOneWidget);
    });

    testWidgets('shows update-required below min_app_version', (tester) async {
      final app = await pumpTestApp(
        tester,
        config: const RemoteAppConfig(
          minAppVersion: PlatformValues(ios: '1.0.0', android: '1.2.0'),
          storeUrls: _storeUrls,
        ),
      );

      expect(app.location, '/update-required');
      expect(find.byType(UpdateRequiredPage), findsOneWidget);
      expect(find.text('يلزم تحديث التطبيق'), findsOneWidget);
      expect(find.text('تحديث التطبيق'), findsOneWidget);

      // Nothing else opens any more.
      await app.go('/store');
      expect(app.location, '/update-required');
    });

    testWidgets('opens the Store at or above min_app_version', (tester) async {
      final app = await pumpTestApp(
        tester,
        config: const RemoteAppConfig(
          minAppVersion: PlatformValues(ios: '9.0.0', android: '1.0.0'),
        ),
      );
      expect(app.location, '/store', reason: 'only this platform counts');
    });

    testWidgets('a 426 later shows update-required', (tester) async {
      final app = await pumpTestApp(
        tester,
        config: const RemoteAppConfig(storeUrls: _storeUrls),
      );
      expect(app.location, '/store');

      // What the update-required interceptor does on 426 (T-0.7).
      app.container.read(onUpdateRequiredProvider)();
      await tester.pumpAndSettle();

      expect(app.location, '/update-required');
      expect(find.text('تحديث التطبيق'), findsOneWidget);
    });
  });

  group('Splash session restore (T-2.3)', () {
    late MemorySessionStore store;
    late User cached;

    setUp(() async {
      cached = await MockFixtures().data(
        'auth_me.json',
        (d) => User.fromJson(d['user'] as Map<String, dynamic>),
      );
      store = MemorySessionStore();
      await store.write(StoredSession(token: '12|abc', user: cached));
    });

    Future<TestApp> start(
      WidgetTester tester,
      FakeAuthRepository auth, {
      RemoteAppConfig config = RemoteAppConfig.defaults,
    }) => pumpTestApp(
      tester,
      store: store,
      config: config,
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );

    testWidgets('a valid token starts signed in', (tester) async {
      final auth = FakeAuthRepository(
        meAnswers: [
          Me(
            user: cached.copyWith(name: 'Omar New'),
            esims: EsimCounts.zero,
          ),
        ],
      );
      final app = await start(tester, auth);
      expect(app.location, '/store');
      final session = app.container.read(sessionProvider);
      expect(session.isSignedIn, isTrue);
      expect(session.user!.name, 'Omar New');
    });

    testWidgets('an invalid token starts as a guest, with no error', (
      tester,
    ) async {
      final auth = FakeAuthRepository(
        meAnswers: [
          const ApiException(
            statusCode: 401,
            errorCode: ApiErrorCode.unauthenticated,
          ),
        ],
      );
      final app = await start(tester, auth);
      expect(app.location, '/store');
      expect(app.container.read(sessionProvider), const SessionGuest());
      expect(store.saved, isNull);
    });

    testWidgets('offline starts signed in with the cached user', (
      tester,
    ) async {
      final auth = FakeAuthRepository(
        meAnswers: [const ApiException(errorCode: ApiErrorCode.networkError)],
      );
      final app = await start(tester, auth);
      expect(app.location, '/store');
      expect(
        app.container.read(sessionProvider),
        SessionSignedIn(token: '12|abc', user: cached),
      );
      // Leave no retry timer behind.
      await app.container.read(sessionProvider.notifier).signOut();
    });

    testWidgets('a suspended account goes to login with the message', (
      tester,
    ) async {
      final auth = FakeAuthRepository(
        meAnswers: [
          const ApiException(
            statusCode: 403,
            errorCode: ApiErrorCode.accountSuspended,
            message: 'حسابك موقوف. تواصل معنا على واتساب.',
          ),
        ],
      );
      final app = await start(tester, auth);
      expect(app.location, startsWith('/auth/login'));
      expect(app.location, contains('reason=suspended'));
      expect(find.text('حسابك موقوف. تواصل معنا على واتساب.'), findsOneWidget);
      expect(store.saved, isNull);
    });

    testWidgets('update-required wins over a suspended account', (
      tester,
    ) async {
      final auth = FakeAuthRepository(
        meAnswers: [
          const ApiException(
            statusCode: 403,
            errorCode: ApiErrorCode.accountSuspended,
          ),
        ],
      );
      final app = await start(
        tester,
        auth,
        config: const RemoteAppConfig(
          minAppVersion: PlatformValues(ios: '1.0.0', android: '2.0.0'),
          storeUrls: _storeUrls,
        ),
      );
      expect(app.location, '/update-required');
    });
  });

  group('UpdateRequiredPage', () {
    Future<ProviderContainer> pumpPage(
      WidgetTester tester, {
      RemoteAppConfig config = const RemoteAppConfig(storeUrls: _storeUrls),
      AppConfigRepository? repository,
      required Future<bool> Function(Uri, LaunchMode) launcher,
      Locale locale = const Locale('en'),
    }) async {
      final container = ProviderContainer(
        overrides: [
          clientInfoProvider.overrideWithValue(testAppClient),
          appConfigRepositoryProvider.overrideWithValue(
            repository ?? FixedAppConfigRepository(config),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(remoteAppConfigProvider.notifier).load();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: locale,
            theme: AppTheme.light(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: UpdateRequiredPage(launcher: launcher),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('opens this platform\'s store page', (tester) async {
      final opened = <Uri>[];
      await pumpPage(
        tester,
        launcher: (uri, mode) async {
          opened.add(uri);
          return true;
        },
      );

      expect(find.text('Update required'), findsOneWidget);
      await tester.tap(find.text('Update app'));
      await tester.pumpAndSettle();

      expect(opened, [Uri.parse(_storeUrls.android!)]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('shows a toast when the store can\'t be opened', (
      tester,
    ) async {
      await pumpPage(tester, launcher: (uri, mode) async => false);
      await tester.tap(find.text('Update app'));
      await tester.pump();
      expect(
        find.text(
          'We couldn’t open the store. Please update the app from the '
          'store directly.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hides the button without a store URL, and reloads the '
        'config to get one', (tester) async {
      final repo = FixedAppConfigRepository();
      final container = await pumpPage(
        tester,
        repository: repo,
        launcher: (uri, mode) async => true,
      );
      expect(find.text('Update app'), findsNothing);

      // The page asked for the config again; this time it has the URLs.
      repo.config = const RemoteAppConfig(storeUrls: _storeUrls);
      await container.read(remoteAppConfigProvider.notifier).load();
      await tester.pumpAndSettle();
      expect(find.text('Update app'), findsOneWidget);
    });

    testWidgets('can\'t be popped', (tester) async {
      await pumpPage(tester, launcher: (uri, mode) async => true);
      final scope = tester.widget<PopScope>(find.byType(PopScope));
      expect(scope.canPop, isFalse);
    });

    testWidgets('works in Arabic', (tester) async {
      await pumpPage(
        tester,
        locale: const Locale('ar'),
        launcher: (uri, mode) async => true,
      );
      expect(find.text('يلزم تحديث التطبيق'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('يلزم تحديث التطبيق'))),
        TextDirection.rtl,
      );
    });
  });

  test('updateRequiredProvider never goes back to false', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(updateRequiredProvider.notifier).require();
    expect(container.read(updateRequiredProvider), isTrue);
  });
}
