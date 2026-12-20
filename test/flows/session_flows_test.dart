// T-R.2 flows: a suspended account is signed out with the server's message,
// and an offline start with a stored token signs in from the cached user.
//
// The mock API covers a session whose account is suspended at start. A
// suspension met on a later signed-in call goes through the Dio session
// interceptor, which the mock repositories don't use, so those flows run
// the app's real repositories against the API.md fixtures (FixtureServer).

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/esims/presentation/esims_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_session_store.dart';
import '../helpers/test_app.dart';
import 'fixture_server.dart';
import 'flow_helpers.dart';

const _suspended = 'حسابك موقوف. تواصل معنا على واتساب.';

void main() {
  late User user;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('403 account_suspended', () {
    testWidgets('on a signed-in call: signed out, login shows the message', (
      tester,
    ) async {
      usePhoneScreen(tester);
      user = await fixtureUser(tester);
      final server = FixtureServer({
        'GET /auth/me': 'auth_me.json',
        'GET /devices/check': 'devices_check_unknown.json',
        'GET /home': 'home.json',
        'GET /esims': 'errors/account_suspended',
      });
      final store = signedInStore(user);
      final app = await pumpTestApp(
        tester,
        store: store,
        overrides: server.overrides,
      );
      await settle(tester);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);

      await tapAndSettle(tester, find.text('شرائحي'));

      // Splash also checks this phone in the background (API.md §3.7).
      expect(server.requests, [
        'GET /auth/me',
        'GET /devices/check',
        'GET /home',
        'GET /esims',
      ]);
      expect(server.tokens.last, '7|abc', reason: 'a signed-in call');
      final session = app.container.read(sessionProvider);
      expect(session.isSignedIn, isFalse);
      expect(store.saved, isNull, reason: 'the stored session is cleared');
      expect(find.byType(LoginPage), findsOneWidget);
      expect(
        app.location,
        AppRoutes.loginLocation(
          from: '/esims',
          reason: SignedOutReason.suspended,
        ),
      );
      expect(find.text(_suspended), findsOneWidget);
    });

    testWidgets('at start (mock API): the session check signs out', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final base = await fixtureUser(tester);
      user = User.fromJson({...base.toJson(), 'phone': '+962790000009'});
      final store = signedInStore(user);
      final app = await pumpTestApp(tester, store: store);
      await settle(tester);

      expect(app.container.read(sessionProvider).isSignedIn, isFalse);
      expect(store.saved, isNull);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(_suspended), findsOneWidget);
    });
  });

  testWidgets('offline start with a stored token: signed in from the cache', (
    tester,
  ) async {
    usePhoneScreen(tester);
    user = await fixtureUser(tester);
    final server = FixtureServer({
      'GET /auth/me': offline,
      'GET /home': offline,
      'GET /esims': offline,
    });
    final store = MemorySessionStore()
      ..write(StoredSession(token: '7|abc', user: user));
    final app = await pumpTestApp(
      tester,
      store: store,
      overrides: server.overrides,
    );
    await settle(tester);

    final session = app.container.read(sessionProvider);
    expect(session, SessionSignedIn(token: '7|abc', user: user));
    expect(app.location, '/store', reason: 'not sent to login');
    expect(store.saved, isNotNull, reason: 'the session is kept');

    // حسابي shows the cached user, not the guest prompt.
    await tapAndSettle(tester, find.text('حسابي'));
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byType(GuestLoginPrompt), findsNothing);
    expect(find.text(user.name), findsWidgets);

    // شرائحي tries the list, fails offline, and stays signed in.
    await tapAndSettle(tester, find.text('شرائحي'));
    expect(find.byType(EsimsPage), findsOneWidget);
    expect(find.byType(GuestLoginPrompt), findsNothing);
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);

    // Back online: the next session check gets through, and stops retrying.
    final notifier = app.container.read(sessionProvider.notifier);
    expect(notifier.retryPending, isTrue);
    server.routes['GET /auth/me'] = 'auth_me.json';
    for (final delay in SessionNotifier.retryDelays) {
      if (!notifier.retryPending) break;
      await tester.pump(delay);
      await settle(tester);
    }
    expect(notifier.retryPending, isFalse);
    // Splash's check, حسابي's refresh, then the retry that got through.
    expect(server.requests.where((r) => r == 'GET /auth/me').length, 3);
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);
    await leave(app);
  });
}
