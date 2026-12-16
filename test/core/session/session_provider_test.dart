import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/memory_session_store.dart';

import '../network/dio_client_test.dart' show FakeAdapter, testClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemorySessionStore store;
  late User user;
  late FakeAuthRepository auth;

  setUpAll(() async {
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() {
    store = MemorySessionStore();
    auth = FakeAuthRepository();
  });

  ProviderContainer start({
    List<dynamic> overrides = const [],
    bool fakeAuth = true,
  }) {
    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        if (fakeAuth) authRepositoryProvider.overrideWithValue(auth),
        ...overrides.cast(),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  SessionNotifier notifier(ProviderContainer c) =>
      c.read(sessionProvider.notifier);

  test(
    'starts unknown, then restores as a guest with nothing stored',
    () async {
      final c = start();
      expect(c.read(sessionProvider), const SessionUnknown());
      await notifier(c).restore();
      expect(c.read(sessionProvider), const SessionGuest());
    },
  );

  test('the token and cached user survive a restart', () async {
    final first = start();
    await notifier(first).signIn(token: '12|abc', user: user);
    first.dispose();

    final second = start();
    await notifier(second).restore();
    final state = second.read(sessionProvider);
    expect(state, SessionSignedIn(token: '12|abc', user: user));
    expect(second.read(apiTokenProvider), '12|abc');
  });

  test('updateUser replaces the cached user and keeps the token', () async {
    final c = start();
    await notifier(c).signIn(token: '12|abc', user: user);
    final renamed = user.copyWith(name: 'Omar H', initials: 'OH');
    await notifier(c).updateUser(renamed);

    expect(c.read(sessionProvider).user, renamed);
    final saved = await store.read();
    expect(saved, StoredSession(token: '12|abc', user: renamed));
  });

  test('updateUser does nothing for a guest', () async {
    final c = start();
    await notifier(c).restore();
    await notifier(c).updateUser(user);
    expect(c.read(sessionProvider), const SessionGuest());
    expect(store.writes, 0);
  });

  test('sign-out clears the token and the user', () async {
    final c = start();
    await notifier(c).signIn(token: '12|abc', user: user);
    await notifier(c).signOut();
    expect(c.read(sessionProvider), const SessionGuest());
    expect(c.read(apiTokenProvider), isNull);
    expect(store.saved, isNull);
  });

  test('expire keeps the reason and message, once', () async {
    final c = start();
    await notifier(c).signIn(token: '12|abc', user: user);
    await notifier(c).expire(SignedOutReason.suspended, 'Suspended');
    await notifier(c).expire(SignedOutReason.sessionExpired);
    expect(
      c.read(sessionProvider),
      const SessionGuest(
        reason: SignedOutReason.suspended,
        message: 'Suspended',
      ),
    );
    expect(store.saved, isNull);
  });

  test('saves run in call order', () async {
    final c = start();
    final n = notifier(c);
    final a = n.signIn(token: '1|a', user: user);
    final b = n.signOut();
    await Future.wait([a, b]);
    expect(store.saved, isNull);
  });

  group('wired to the API client', () {
    late FakeAdapter adapter;
    late ProviderContainer c;
    late Dio dio;

    setUp(() async {
      adapter = FakeAdapter();
      c = start(
        fakeAuth: false,
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig.fromValues(
              useMockApi: 'false',
              apiBaseUrl: 'https://api.test',
            ),
          ),
          clientInfoProvider.overrideWithValue(testClient),
          apiLanguageCodeProvider.overrideWithValue('ar'),
        ],
      );
      await notifier(c).signIn(token: '12|abc', user: user);
      dio = c.read(dioProvider)..httpClientAdapter = adapter;
    });

    Future<void> call() async {
      try {
        await dio.get<Object?>('/auth/me');
      } on DioException catch (_) {}
      await Future<void>.delayed(Duration.zero);
    }

    test('sends the session token', () async {
      adapter.reply(200, {'status': true, 'message': 'OK', 'data': {}});
      await call();
      expect(adapter.requests.single.headers['Authorization'], 'Bearer 12|abc');
    });

    test('401 unauthenticated → guest, session expired', () async {
      final body = await MockFixtures().load('errors/unauthenticated.json');
      adapter.reply(401, body['body'] as Object);
      await call();
      final state = c.read(sessionProvider) as SessionGuest;
      expect(state.reason, SignedOutReason.sessionExpired);
      expect(store.saved, isNull);
    });

    test('403 account_suspended → guest, suspended, server message', () async {
      final body = await MockFixtures().load('errors/account_suspended.json');
      adapter.reply(403, body['body'] as Object);
      await call();
      final state = c.read(sessionProvider) as SessionGuest;
      expect(state.reason, SignedOutReason.suspended);
      expect(state.message, 'حسابك موقوف. تواصل معنا على واتساب.');
      expect(store.saved, isNull);
      expect(c.read(apiTokenProvider), isNull);
    });
  });

  group('restore with /auth/me (T-2.3)', () {
    late Me fresh;

    setUp(() {
      fresh = Me(
        user: user.copyWith(name: 'Omar Renamed', initials: 'OR'),
        esims: EsimCounts.zero,
      );
      store.saved = null;
      SessionNotifier.retryDelays = const [Duration(milliseconds: 1)];
    });

    tearDown(() {
      SessionNotifier.restoreWait = const Duration(seconds: 5);
      SessionNotifier.retryDelays = const [
        Duration(seconds: 5),
        Duration(seconds: 15),
        Duration(seconds: 30),
        Duration(seconds: 60),
      ];
    });

    Future<ProviderContainer> restored() async {
      await store.write(StoredSession(token: '12|abc', user: user));
      final c = start();
      await notifier(c).restore();
      return c;
    }

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 20));

    test('no token: a guest, and /auth/me is not called', () async {
      final c = start();
      await notifier(c).restore();
      expect(c.read(sessionProvider), const SessionGuest());
      expect(auth.meCalls, 0);
    });

    test('a valid token starts signed in and refreshes the user', () async {
      auth.meAnswers.add(fresh);
      final c = await restored();
      expect(
        c.read(sessionProvider),
        SessionSignedIn(token: '12|abc', user: fresh.user),
      );
      expect(auth.meQuiet, [true]);
      await settle();
      expect(
        await store.read(),
        StoredSession(token: '12|abc', user: fresh.user),
        reason: 'a successful /auth/me updates the cached user',
      );
    });

    test('an invalid token starts as a plain guest', () async {
      auth.meAnswers.add(
        const ApiException(
          statusCode: 401,
          errorCode: ApiErrorCode.unauthenticated,
          message: 'Unauthenticated',
        ),
      );
      final c = await restored();
      expect(c.read(sessionProvider), const SessionGuest());
      await settle();
      expect(store.saved, isNull);
    });

    test('account_suspended signs out with the server message', () async {
      auth.meAnswers.add(
        const ApiException(
          statusCode: 403,
          errorCode: ApiErrorCode.accountSuspended,
          message: 'Suspended',
        ),
      );
      final c = await restored();
      expect(
        c.read(sessionProvider),
        const SessionGuest(
          reason: SignedOutReason.suspended,
          message: 'Suspended',
        ),
      );
      await settle();
      expect(store.saved, isNull);
    });

    test('offline: signed in with the cached user, refreshed later', () async {
      final back = Completer<Me>();
      auth.meAnswers.addAll([
        const ApiException(errorCode: ApiErrorCode.networkError),
        const ApiException(errorCode: ApiErrorCode.networkError),
        back,
      ]);
      final c = await restored();
      expect(
        c.read(sessionProvider),
        SessionSignedIn(token: '12|abc', user: user),
      );
      expect(notifier(c).retryPending, isTrue);

      await settle();
      expect(auth.meCalls, 3, reason: 'retried while offline');
      expect(c.read(sessionProvider).user, user);

      back.complete(fresh); // The network is back.
      await settle();
      expect(c.read(sessionProvider).user, fresh.user);
      expect((await store.read())!.user, fresh.user);
      expect(notifier(c).retryPending, isFalse);
    });

    test('other errors also keep the cached user and retry', () async {
      auth.meAnswers.addAll([
        const ApiException(statusCode: 500, errorCode: 'server_error'),
        StateError('boom'),
      ]);
      final c = await restored();
      await settle();
      expect(c.read(sessionProvider).user, user);
      expect(auth.meCalls, 3);
    });

    test('a 401 after Splash expires the session with its reason', () async {
      auth.meAnswers.addAll([
        const ApiException(errorCode: ApiErrorCode.networkError),
        const ApiException(
          statusCode: 401,
          errorCode: ApiErrorCode.unauthenticated,
        ),
      ]);
      final c = await restored();
      await settle();
      expect(
        (c.read(sessionProvider) as SessionGuest).reason,
        SignedOutReason.sessionExpired,
      );
    });

    test('Splash waits at most restoreWait; a late answer applies', () async {
      SessionNotifier.restoreWait = const Duration(milliseconds: 5);
      final slow = Completer<Me>();
      auth.meAnswers.add(slow);
      final c = await restored();
      expect(c.read(sessionProvider).user, user);

      slow.complete(fresh);
      await settle();
      expect(c.read(sessionProvider).user, fresh.user);
    });

    test('a late answer for an old session is ignored', () async {
      SessionNotifier.restoreWait = const Duration(milliseconds: 5);
      final slow = Completer<Me>();
      auth.meAnswers.add(slow);
      final c = await restored();
      await notifier(c).signIn(token: '13|new', user: user);

      slow.complete(fresh);
      await settle();
      expect(
        c.read(sessionProvider),
        SessionSignedIn(token: '13|new', user: user),
      );
    });

    test('signing out stops the retries', () async {
      auth.meAnswers.add(
        const ApiException(errorCode: ApiErrorCode.networkError),
      );
      final c = await restored();
      expect(notifier(c).retryPending, isTrue);
      await notifier(c).signOut();
      expect(notifier(c).retryPending, isFalse);
      await settle();
      expect(auth.meCalls, 1);
    });
  });

  group('logout', () {
    test('deletes the token on the server, then clears everything', () async {
      final c = start();
      await notifier(c).signIn(token: '12|abc', user: user);
      await notifier(c).logout();
      expect(auth.logoutCalls, 1);
      expect(c.read(sessionProvider), const SessionGuest());
      expect(c.read(apiTokenProvider), isNull);
      expect(store.saved, isNull);
    });

    test('a failed request still clears everything', () async {
      auth.logoutError = const ApiException(
        errorCode: ApiErrorCode.networkError,
      );
      final c = start();
      await notifier(c).signIn(token: '12|abc', user: user);
      await notifier(c).logout();
      expect(c.read(sessionProvider), const SessionGuest());
      expect(store.saved, isNull);
    });

    test('a guest logout calls nothing', () async {
      final c = start();
      await notifier(c).restore();
      await notifier(c).logout();
      expect(auth.logoutCalls, 0);
    });
  });

  test('signInWith signs in with an AuthResult', () async {
    final c = start();
    await notifier(c).signInWith(AuthResult(token: '14|x', user: user));
    expect(c.read(sessionProvider), SessionSignedIn(token: '14|x', user: user));
    expect(await store.read(), StoredSession(token: '14|x', user: user));
  });

  group('restore through the real API client', () {
    late FakeAdapter adapter;

    ProviderContainer realStart() => start(
      fakeAuth: false,
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig.fromValues(
            useMockApi: 'false',
            apiBaseUrl: 'https://api.test',
          ),
        ),
        clientInfoProvider.overrideWithValue(testClient),
        apiLanguageCodeProvider.overrideWithValue('ar'),
      ],
    );

    setUp(() async {
      adapter = FakeAdapter();
      await store.write(StoredSession(token: '12|abc', user: user));
    });

    test(
      'a 401 at Splash is a plain guest (the interceptor stays out)',
      () async {
        final c = realStart();
        c.read(dioProvider).httpClientAdapter = adapter;
        final body = await MockFixtures().load('errors/unauthenticated.json');
        adapter.reply(401, body['body'] as Object);

        await notifier(c).restore();
        expect(adapter.requests.single.path, '/auth/me');
        expect(
          adapter.requests.single.headers['Authorization'],
          'Bearer 12|abc',
        );
        expect(c.read(sessionProvider), const SessionGuest());
      },
    );

    test('a valid token refreshes the user from /auth/me', () async {
      final c = realStart();
      c.read(dioProvider).httpClientAdapter = adapter;
      final me = await MockFixtures().load('auth_me.json');
      (me['data'] as Map)['user'] = {
        ...(me['data'] as Map)['user'] as Map,
        'name': 'Omar Server',
      };
      adapter.reply(200, me);

      await notifier(c).restore();
      expect(c.read(sessionProvider).user!.name, 'Omar Server');
    });
  });
}
