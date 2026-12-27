// Profile / حسابي (11): the guest prompt with Language and Help, the
// signed-in card and menu, the awaiting-payment badge from `/auth/me`, the
// saved-cards flag, logout, and golden images compared with Stitch
// `84d0db7f`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/app_text_field.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/core/widgets/menu_tile.dart';
import 'package:jawroam_app/core/widgets/progress_dialog.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// `POST /auth/logout` answers when the test lets it.
class _SlowLogout extends FakeAuthRepository {
  _SlowLogout(List<Object> meAnswers) : super(meAnswers: meAnswers);

  final release = Completer<void>();

  @override
  Future<void> logout() async {
    logoutCalls++;
    await release.future;
  }
}

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  MemorySessionStore signedIn([User? who]) =>
      MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: who ?? user));

  /// `/auth/me` answers: the one Splash asks, then Profile's.
  FakeAuthRepository auth({int awaiting = 1, User? fresh}) =>
      FakeAuthRepository(
        meAnswers: [
          for (var i = 0; i < 2; i++)
            Me(
              user: fresh ?? user,
              esims: EsimCounts(total: 11, awaitingPayment: awaiting),
            ),
        ],
      );

  Future<TestApp> open(
    WidgetTester tester, {
    FakeAuthRepository? repo,
    bool signedInUser = true,
    User? who,
    RemoteAppConfig config = RemoteAppConfig.defaults,
  }) async {
    final app = await pumpTestApp(
      tester,
      store: signedInUser ? signedIn(who) : null,
      config: config,
      overrides: [authRepositoryProvider.overrideWithValue(repo ?? auth())],
    );
    await app.go('/account');
    return app;
  }

  Finder tile(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(MenuTile));

  testWidgets('a guest sees the login prompt, Language and Help', (
    tester,
  ) async {
    final repo = auth();
    final app = await open(tester, repo: repo, signedInUser: false);
    expect(app.location, '/account');
    expect(find.byType(GuestLoginPrompt), findsOneWidget);
    expect(find.byType(MenuTile), findsNWidgets(2));
    expect(tile('اللغة'), findsOneWidget);
    expect(tile('المساعدة'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsNothing);
    expect(find.text('جوروم • الإصدار \u20661.0.0\u2069'), findsOneWidget);
    expect(repo.meCalls, 0);

    await tester.ensureVisible(find.text('المساعدة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المساعدة'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.toString(), '/account/help');
  });

  testWidgets('signed in: the card, the menu and the awaiting badge', (
    tester,
  ) async {
    final app = await open(tester);
    expect(find.text('Omar Ali'), findsOneWidget);
    expect(find.text('OA'), findsOneWidget);
    expect(find.text('+962 79 123 4567'), findsOneWidget);
    expect(find.text('موثّق'), findsOneWidget);
    expect(find.text('تعديل الحساب'), findsOneWidget);

    expect(
      [
        for (final w in tester.widgetList<MenuTile>(find.byType(MenuTile)))
          w.label,
      ],
      ['طلباتي', 'اللغة', 'تغيير كلمة السر', 'المساعدة'],
    );
    expect(tester.widget<MenuTile>(tile('طلباتي')).badgeCount, 1);
    expect(tester.widget<MenuTile>(tile('اللغة')).value, 'العربية');
    expect(find.text('الإشعارات'), findsNothing);
    expect(find.text('طرق الدفع المحفوظة'), findsNothing);

    await tester.tap(find.text('طلباتي'));
    // The orders list has a pulsing dot that never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.location, '/esims');
    await app.go('/store');
  });

  testWidgets('no badge with no orders awaiting payment', (tester) async {
    await open(tester, repo: auth(awaiting: 0));
    expect(tester.widget<MenuTile>(tile('طلباتي')).badgeCount, 0);
    expect(
      find.descendant(of: tile('طلباتي'), matching: find.text('0')),
      findsNothing,
    );
  });

  testWidgets('a failed /auth/me keeps the page and hides the badge', (
    tester,
  ) async {
    final repo = FakeAuthRepository(
      meAnswers: [
        Me(user: user, esims: EsimCounts.zero),
        const ApiException(errorCode: 'server_error', statusCode: 500),
      ],
    );
    await open(tester, repo: repo);
    expect(find.text('Omar Ali'), findsOneWidget);
    expect(tester.widget<MenuTile>(tile('طلباتي')).badgeCount, isNull);
  });

  testWidgets('a failed pull to refresh keeps the page and says so', (
    tester,
  ) async {
    final repo = FakeAuthRepository(
      meAnswers: [
        for (var i = 0; i < 2; i++)
          Me(
            user: user,
            esims: const EsimCounts(total: 11, awaitingPayment: 1),
          ),
        const ApiException(errorCode: ApiErrorCode.networkError),
      ],
    );
    await open(tester, repo: repo);
    await tester.fling(find.text('Omar Ali'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
    expect(find.text('Omar Ali'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('/auth/me refreshes the cached user', (tester) async {
    final app = await open(
      tester,
      repo: auth(
        fresh: user.copyWith(name: 'Lina Haddad', initials: 'LH'),
      ),
    );
    expect(find.text('Lina Haddad'), findsOneWidget);
    expect(app.container.read(sessionProvider).user!.name, 'Lina Haddad');
  });

  testWidgets('saved payment methods show with the saved_cards flag', (
    tester,
  ) async {
    await open(
      tester,
      config: const RemoteAppConfig(
        features: FeatureFlags(cardPayment: true, savedCards: true),
      ),
    );
    expect(tile('طرق الدفع المحفوظة'), findsOneWidget);
  });

  testWidgets('edit account and change password open their pages', (
    tester,
  ) async {
    final app = await open(tester);
    await tester.tap(find.text('تعديل الحساب'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.toString(), '/account/edit');

    await app.go('/account');
    await tester.tap(find.text('تغيير كلمة السر'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.toString(), '/account/password');
  });

  testWidgets('"Add email" shows only without an email, and opens its field', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('أضف إيميل'), findsNothing);

    final noEmail = user.copyWith(clearEmail: true);
    final app = await open(
      tester,
      repo: auth(fresh: noEmail),
      who: noEmail,
    );
    await tester.tap(find.text('أضف إيميل'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/account/edit');
    final email = tester.widget<EditableText>(
      find.descendant(
        of: find.widgetWithText(AppTextField, 'البريد الإلكتروني'),
        matching: find.byType(EditableText),
      ),
    );
    expect(email.focusNode.hasFocus, isTrue);
  });

  testWidgets('logout asks first, then goes to the Store as a guest', (
    tester,
  ) async {
    final repo = auth();
    final app = await open(tester, repo: repo);

    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    expect(find.text('بدك تسجّل خروج؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);

    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('تسجيل الخروج'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.logoutCalls, 1);
    expect(app.container.read(sessionProvider), isA<SessionGuest>());
    expect(app.location, '/store');
  });

  testWidgets('logout shows progress until the server calls end, and can’t '
      'be started twice', (tester) async {
    final repo = _SlowLogout(auth().meAnswers);
    final app = await open(tester, repo: repo);

    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('تسجيل الخروج'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProgressDialog), findsOneWidget);
    expect(find.text('عم نسجّل خروجك…'), findsOneWidget);
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);

    // The page under it can't be used: no second dialog, and back waits.
    await tester.tap(find.text('تسجيل الخروج').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('بدك تسجّل خروج؟'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProgressDialog), findsOneWidget);

    repo.release.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ProgressDialog), findsNothing);
    expect(repo.logoutCalls, 1);
    expect(app.container.read(sessionProvider), isA<SessionGuest>());
    expect(app.location, '/store');
  });

  testWidgets('English: LTR with the English labels', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    await open(tester);
    expect(find.text('Account'), findsWidgets);
    expect(tester.widget<MenuTile>(tile('Language')).value, 'English');
    expect(find.text('Jawroam • Version \u20661.0.0\u2069'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ProfilePage))),
      TextDirection.ltr,
    );
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('11, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(tester, repo: auth(awaiting: 2));
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(ProfilePage),
          matchesGoldenFile(goldenFile('11_profile', locale)),
        );
      });

      testWidgets('11 without an email, ${locale.languageCode}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        final noEmail = user.copyWith(clearEmail: true);
        await open(
          tester,
          repo: auth(awaiting: 2, fresh: noEmail),
          who: noEmail,
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(ProfilePage),
          matchesGoldenFile(goldenFile('11_profile_no_email', locale)),
        );
      });

      testWidgets('11 guest, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(tester, signedInUser: false);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(ProfilePage),
          matchesGoldenFile(goldenFile('11_profile_guest', locale)),
        );
      });
    }
  });
}
