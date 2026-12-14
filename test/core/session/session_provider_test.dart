import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';

import '../network/dio_client_test.dart' show FakeAdapter, testClient;

/// Keeps the session in memory, like secure storage across a restart.
class MemorySessionStore implements SessionStore {
  String? saved;
  int writes = 0;

  @override
  Future<StoredSession?> read() async => saved == null
      ? null
      : StoredSession.fromJson(jsonDecode(saved!) as Map<String, dynamic>);

  @override
  Future<void> write(StoredSession session) async {
    writes++;
    saved = jsonEncode(session.toJson());
  }

  @override
  Future<void> clear() async => saved = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemorySessionStore store;
  late User user;

  setUpAll(() async {
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => store = MemorySessionStore());

  ProviderContainer start({List<dynamic> overrides = const []}) {
    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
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
      expect(state.message, 'تم إيقاف حسابك. يرجى التواصل مع الدعم.');
      expect(store.saved, isNull);
      expect(c.read(apiTokenProvider), isNull);
    });
  });
}
