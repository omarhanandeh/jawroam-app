// Language sheet (11.3): switching the language and direction at once, the
// `/app-config` reload in the new language, `PATCH /settings` when signed
// in (and not for guests), a failed save keeping the new language, and
// golden images compared with Stitch `cab49653`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/account/presentation/language_sheet.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_account_repository.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// Counts the fetches. (That they're sent in the new language is the
/// `Accept-Language` interceptor's job, tested with the Dio client.)
class _CountingConfigRepository implements AppConfigRepository {
  int fetches = 0;

  @override
  Future<RemoteAppConfig> fetch() async {
    fetches++;
    return RemoteAppConfig.defaults;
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

  late TestApp app;

  Future<TestApp> open(
    WidgetTester tester, {
    FakeAccountRepository? account,
    bool signedInUser = true,
    _CountingConfigRepository? config,
  }) async {
    app = await pumpTestApp(
      tester,
      store: signedInUser
          ? (MemorySessionStore()
              ..write(StoredSession(token: '7|abc', user: user)))
          : null,
      configRepository: config,
      overrides: [
        accountRepositoryProvider.overrideWithValue(
          account ?? FakeAccountRepository(),
        ),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            meAnswers: [
              for (var i = 0; i < 2; i++)
                Me(user: user, esims: EsimCounts.zero),
            ],
          ),
        ),
      ],
    );
    await app.go('/account');
    return app;
  }

  Finder inSheet(String text) => find.descendant(
    of: find.byType(LanguageSheet),
    matching: find.text(text),
  );

  Future<void> openSheet(WidgetTester tester, {String label = 'اللغة'}) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSheet), findsOneWidget);
  }

  SelectableOptionCard card(WidgetTester tester, String title) =>
      tester.widget<SelectableOptionCard>(
        find.widgetWithText(SelectableOptionCard, title),
      );

  TextDirection direction(WidgetTester tester) =>
      Directionality.of(tester.element(find.byType(ProfilePage)));

  testWidgets('shows both languages with the current one selected', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    expect(card(tester, 'العربية').selected, isTrue);
    expect(card(tester, 'English').selected, isFalse);
    expect(card(tester, 'English').titleDirection, TextDirection.ltr);
  });

  testWidgets('English switches at once, saves it, and reloads the config', (
    tester,
  ) async {
    final updated = user.copyWith(locale: 'en');
    final account = FakeAccountRepository(settingsAnswers: [updated]);
    final config = _CountingConfigRepository();
    await open(tester, account: account, config: config);
    expect(config.fetches, 1);

    await openSheet(tester);
    await tester.tap(inSheet('English'));
    await tester.pumpAndSettle();

    expect(find.byType(LanguageSheet), findsNothing);
    expect(direction(tester), TextDirection.ltr);
    expect(find.text('Account'), findsWidgets);
    expect(account.settingsLocales, ['en']);
    expect(app.container.read(sessionProvider).user!.locale, 'en');
    expect(config.fetches, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocaleNotifier.key), 'en');

    // And back.
    await openSheet(tester, label: 'Language');
    expect(card(tester, 'English').selected, isTrue);
  });

  testWidgets('picking the current language does nothing', (tester) async {
    final account = FakeAccountRepository();
    await open(tester, account: account);
    await openSheet(tester);
    await tester.tap(inSheet('العربية'));
    await tester.pumpAndSettle();
    expect(account.settingsLocales, isEmpty);
    expect(direction(tester), TextDirection.rtl);
  });

  testWidgets('a failed save keeps the new language', (tester) async {
    final account = FakeAccountRepository(
      settingsAnswers: [
        const ApiException(errorCode: 'server_error', statusCode: 500),
      ],
    );
    await open(tester, account: account);
    await openSheet(tester);
    await tester.tap(inSheet('English'));
    await tester.pumpAndSettle();
    expect(account.settingsLocales, ['en']);
    expect(direction(tester), TextDirection.ltr);
    expect(app.container.read(localeProvider).languageCode, 'en');
    expect(app.container.read(sessionProvider).user!.locale, 'ar');
  });

  testWidgets('guests switch without calling the server', (tester) async {
    final account = FakeAccountRepository();
    await open(tester, account: account, signedInUser: false);
    await openSheet(tester);
    await tester.tap(inSheet('English'));
    await tester.pumpAndSettle();
    expect(direction(tester), TextDirection.ltr);
    expect(account.settingsLocales, isEmpty);
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('11.3, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(tester);
        await openSheet(
          tester,
          label: locale.languageCode == 'ar' ? 'اللغة' : 'Language',
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.3_language_sheet', locale)),
        );
      });
    }
  });
}
