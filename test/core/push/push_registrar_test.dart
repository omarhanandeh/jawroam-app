// T-6.6: when the push token is registered and removed.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/push/push_permission.dart';
import 'package:jawroam_app/core/push/push_registrar.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/notifications/data/push_tokens_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/memory_session_store.dart';
import '../../helpers/test_app.dart' show testAppClient;

/// The config, with a switchable flag.
class _Config extends RemoteAppConfigNotifier {
  _Config(this._push);

  final bool _push;

  @override
  RemoteAppConfig build() =>
      RemoteAppConfig(features: FeatureFlags(pushNotifications: _push));

  void setPush(bool on) =>
      state = RemoteAppConfig(features: FeatureFlags(pushNotifications: on));
}

/// Records `logout` in the same list as the push calls, to check the order.
class _OrderedAuth extends FakeAuthRepository {
  _OrderedAuth(this.log);

  final List<Object> log;

  @override
  Future<void> logout() async {
    log.add('auth logout');
    await super.logout();
  }
}

/// Fails the first registration.
class _FlakyTokens extends MockPushTokensRepository {
  _FlakyTokens(super.fixtures, {super.signedInUser});

  int failures = 1;

  @override
  Future<void> register(PushTokenRegistration registration) async {
    if (failures > 0) {
      failures--;
      calls.add(registration);
      throw StateError('network down');
    }
    return super.register(registration);
  }
}

/// `DELETE /push-tokens` never gets through.
class _OfflineRemove extends MockPushTokensRepository {
  _OfflineRemove(super.fixtures, {super.signedInUser});

  @override
  Future<void> remove() async {
    calls.add('remove');
    throw StateError('offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late User user;
  late MockPushService service;
  late MockPushTokensRepository tokens;
  late MemorySessionStore store;
  late List<Object> log;

  setUpAll(() async {
    MockDelay.duration = Duration.zero;
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() {
    service = MockPushService(allowed: true);
    store = MemorySessionStore();
  });

  Future<ProviderContainer> start({
    bool push = true,
    bool flaky = false,
    bool removeFails = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late ProviderContainer c;
    final fixtures = MockFixtures();
    User? signedIn() => c.read(sessionProvider).user;
    tokens = flaky
        ? _FlakyTokens(fixtures, signedInUser: signedIn)
        : removeFails
        ? _OfflineRemove(fixtures, signedInUser: signedIn)
        : MockPushTokensRepository(fixtures, signedInUser: signedIn);
    log = tokens.calls;
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        sessionStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(_OrderedAuth(log)),
        clientInfoProvider.overrideWithValue(testAppClient),
        pushServiceProvider.overrideWithValue(service),
        pushTokensRepositoryProvider.overrideWithValue(tokens),
        remoteAppConfigProvider.overrideWith(() => _Config(push)),
        accountRepositoryProvider.overrideWithValue(_Account()),
      ],
    );
    addTearDown(c.dispose);
    c.read(pushRegistrarProvider);
    await c.read(pushPermissionProvider.notifier).refresh();
    return c;
  }

  /// Waits for every queued step.
  Future<void> settle(ProviderContainer c) async {
    for (var i = 0; i < 3; i++) {
      await c.read(pushRegistrarProvider).sync();
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> signIn(ProviderContainer c, [String token = '7|abc']) =>
      c.read(sessionProvider.notifier).signIn(token: token, user: user);

  test('sign-in registers once, with the four fields', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    expect(tokens.registrations, [
      const PushTokenRegistration(
        token: 'mock-fcm-token',
        platform: 'android',
        locale: 'ar',
        appVersion: '1.0.0',
      ),
    ]);
  });

  test(
    'session restore registers (every launch, so app updates too)',
    () async {
      store.write(StoredSession(token: '7|abc', user: user));
      final c = await start();
      await c.read(sessionProvider.notifier).restore();
      await settle(c);
      expect(tokens.registrations, hasLength(1));
    },
  );

  test('flag off: nothing, then the flag turns on: registers', () async {
    final c = await start(push: false);
    await signIn(c);
    await settle(c);
    expect(tokens.calls, isEmpty);

    (c.read(remoteAppConfigProvider.notifier) as _Config).setPush(true);
    await settle(c);
    expect(tokens.registrations, hasLength(1));
  });

  test('signed out: nothing', () async {
    final c = await start();
    await settle(c);
    expect(tokens.calls, isEmpty);
  });

  test('not allowed: nothing, then allowed on resume: registers', () async {
    service.setAllowed(false);
    final c = await start();
    await signIn(c);
    await settle(c);
    expect(tokens.calls, isEmpty);

    service.setAllowed(true);
    await c.read(pushPermissionProvider.notifier).refresh();
    await settle(c);
    expect(tokens.registrations, hasLength(1));
  });

  test('no FCM token (Firebase not set up yet): nothing', () async {
    service = MockPushService(allowed: true, token: null);
    final c = await start();
    await signIn(c);
    await settle(c);
    expect(tokens.calls, isEmpty);
  });

  test('a language change registers again with the new locale', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    await c.read(localeProvider.notifier).setLocale(const Locale('en'));
    await settle(c);
    expect(tokens.registrations.map((r) => r.locale), ['ar', 'en']);
  });

  test('a new FCM token registers again', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    service.emitToken('fresh-token');
    await settle(c);
    expect(tokens.registrations.map((r) => r.token), [
      'mock-fcm-token',
      'fresh-token',
    ]);
  });

  test('nothing changed: no second register', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    await c.read(pushPermissionProvider.notifier).refresh();
    await c.read(sessionProvider.notifier).updateUser(user);
    await settle(c);
    expect(tokens.registrations, hasLength(1));
  });

  test('another account signs in: registers for it', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    await c.read(sessionProvider.notifier).signOut();
    await signIn(c, '8|other');
    await settle(c);
    expect(tokens.registrations, hasLength(2));
  });

  test('logout: DELETE first, then POST /auth/logout', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    await c.read(sessionProvider.notifier).logout();
    expect(log.skip(1), ['remove', 'auth logout']);
    expect(c.read(sessionProvider), const SessionGuest());
  });

  group('the session ends: the FCM token is deleted on the device', () {
    test('logout, after the server calls', () async {
      final c = await start();
      await signIn(c);
      await settle(c);
      expect(service.deleted, isEmpty);
      await c.read(sessionProvider.notifier).logout();
      await settle(c);
      expect(service.deleted, ['mock-fcm-token']);
      expect(c.read(pushRegistrarProvider).registered, isFalse);
    });

    test(
      'logout offline: the server keeps its copy, the device has none',
      () async {
        // Neither DELETE /push-tokens nor POST /auth/logout gets through.
        final c = await start(removeFails: true);
        await signIn(c);
        await settle(c);
        (c.read(authRepositoryProvider) as FakeAuthRepository).logoutError =
            StateError('offline');
        await c.read(sessionProvider.notifier).logout();
        await settle(c);
        expect(c.read(sessionProvider), const SessionGuest());
        expect(service.deleted, ['mock-fcm-token']);
      },
    );

    test('a 401 or a suspension (no logout call)', () async {
      for (final reason in SignedOutReason.values) {
        service = MockPushService(allowed: true);
        final c = await start();
        await signIn(c);
        await settle(c);
        await c.read(sessionProvider.notifier).expire(reason);
        await settle(c);
        expect(service.deleted, hasLength(1), reason: reason.name);
      }
    });

    test('the next sign-in registers the new token', () async {
      final c = await start();
      await signIn(c);
      await settle(c);
      await c.read(sessionProvider.notifier).logout();
      await settle(c);
      await signIn(c, '8|def');
      await settle(c);
      final last = tokens.registrations.last;
      expect(last.token, isNot('mock-fcm-token'));
      expect(last.token, await service.token());
    });

    test('a guest who was never signed in: nothing to delete', () async {
      final c = await start();
      await c.read(sessionProvider.notifier).restore();
      await settle(c);
      expect(service.deleted, isEmpty);
    });
  });

  test('logout with the flag off: no DELETE', () async {
    final c = await start(push: false);
    await signIn(c);
    await c.read(sessionProvider.notifier).logout();
    expect(log, ['auth logout']);
  });

  test('turned off in settings after registering: DELETE', () async {
    final c = await start();
    await signIn(c);
    await settle(c);
    service.setAllowed(false);
    await c.read(pushPermissionProvider.notifier).refresh();
    await settle(c);
    expect(tokens.calls.last, 'remove');
    expect(c.read(pushRegistrarProvider).registered, isFalse);
  });

  test('a failed register is tried again at the next trigger', () async {
    final c = await start(flaky: true);
    await signIn(c);
    // The sign-in's attempt fails; the next sync (any trigger) succeeds.
    await settle(c);
    expect((tokens as _FlakyTokens).failures, 0);
    expect(tokens.registrations, hasLength(2));
    expect(c.read(pushRegistrarProvider).registered, isTrue);
    // And then nothing more is sent.
    await settle(c);
    expect(tokens.registrations, hasLength(2));
  });
}

/// `PATCH /settings` after a language change; nothing else is called.
class _Account extends Fake implements AccountRepository {
  @override
  Future<User> updateSettings({required String locale}) async =>
      throw StateError('offline');
}
