// Edit account (11.2): save disabled until something changes, a name-only
// save without a password, the password dialog for an email change with
// `wrong_password` and `too_many_attempts` in it, `email_taken` on the
// field, the session user and its cache updated, and golden images
// matching Stitch 11.2.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/account/presentation/edit_account_page.dart';
import 'package:jawroam_app/features/account/presentation/widgets/confirm_password_dialog.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_account_repository.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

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

  Future<(TestApp, MemorySessionStore)> open(
    WidgetTester tester,
    FakeAccountRepository account, {
    String editLabel = 'تعديل الحساب',
    User? who,
  }) async {
    final signedIn = who ?? user;
    final store = MemorySessionStore()
      ..write(StoredSession(token: '7|abc', user: signedIn));
    final app = await pumpTestApp(
      tester,
      store: store,
      config: _config,
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            meAnswers: [
              for (var i = 0; i < 2; i++)
                Me(user: signedIn, esims: EsimCounts.zero),
            ],
          ),
        ),
        ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
      ],
    );
    await app.go('/account');
    await tester.tap(find.text(editLabel));
    await tester.pumpAndSettle();
    expect(find.byType(EditAccountPage), findsOneWidget);
    return (app, store);
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(EditableText),
  );

  AppButton saveButton(WidgetTester tester) =>
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'حفظ التغييرات'));

  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.text('حفظ التغييرات'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the user, and save waits for a change', (tester) async {
    final account = FakeAccountRepository();
    await open(tester, account);
    expect(find.text('OA'), findsOneWidget);
    expect(find.text('Omar Ali'), findsOneWidget);
    expect(find.text('omar@example.com'), findsOneWidget);
    expect(find.text('موثّق'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(field('الاسم الكامل'), 'Omar Ali ');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNull, reason: 'only spaces');

    await tester.enterText(field('الاسم الكامل'), 'O');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('الاسم لازم يكون بين 2 و100 حرف'), findsOneWidget);

    await tester.enterText(field('الاسم الكامل'), 'Omar Haddad');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);

    await tester.enterText(field('البريد الإلكتروني'), 'not-an-email');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('الإيميل مش صحيح'), findsOneWidget);
  });

  testWidgets('a name change saves without a password and updates the '
      'session and its cache', (tester) async {
    final saved = user.copyWith(name: 'Omar Haddad', initials: 'OH');
    final account = FakeAccountRepository(profileAnswers: [saved]);
    final (app, store) = await open(tester, account);

    await tester.enterText(field('الاسم الكامل'), '  Omar Haddad ');
    await tester.pump();
    await tapSave(tester);

    expect(find.byType(ConfirmPasswordDialog), findsNothing);
    expect(account.profileCalls, [
      {'name': 'Omar Haddad', 'email': null, 'current_password': null},
    ]);
    expect(app.container.read(sessionProvider).user, saved);
    expect((await store.read())?.user, saved);
    expect(find.byType(EditAccountPage), findsNothing);
    expect(find.text('تم حفظ التغييرات'), findsOneWidget);
    expect(find.text('Omar Haddad'), findsOneWidget);
  });

  testWidgets('an email change asks for the password first', (tester) async {
    final saved = user.copyWith(email: 'omar@new.jo');
    final account = FakeAccountRepository(profileAnswers: [saved]);
    final (app, _) = await open(tester, account);

    await tester.enterText(field('البريد الإلكتروني'), 'omar@new.jo');
    await tester.pump();
    await tapSave(tester);
    expect(find.byType(ConfirmPasswordDialog), findsOneWidget);
    expect(account.profileCalls, isEmpty);

    // Cancel sends nothing and keeps the edit.
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmPasswordDialog), findsNothing);
    expect(account.profileCalls, isEmpty);
    expect(find.text('omar@new.jo'), findsOneWidget);

    await tapSave(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(ConfirmPasswordDialog),
        matching: find.byType(EditableText),
      ),
      'secret1',
    );
    await tester.pump();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    expect(account.profileCalls, [
      {'name': null, 'email': 'omar@new.jo', 'current_password': 'secret1'},
    ]);
    expect(app.container.read(sessionProvider).user?.email, 'omar@new.jo');
    expect(find.byType(EditAccountPage), findsNothing);
    expect(find.text('تم حفظ التغييرات'), findsOneWidget);
  });

  Future<void> confirm(WidgetTester tester, String password) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(ConfirmPasswordDialog),
        matching: find.byType(EditableText),
      ),
      password,
    );
    await tester.pump();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
  }

  testWidgets('the email can be removed, with the password', (tester) async {
    final account = FakeAccountRepository(
      profileAnswers: [user.copyWith(clearEmail: true)],
    );
    final (app, _) = await open(tester, account);
    expect(find.text('اختياري'), findsOneWidget);
    await tester.enterText(field('البريد الإلكتروني'), ' ');
    await tester.pump();
    expect(find.text('الإيميل مش صحيح'), findsNothing);
    await tapSave(tester);
    expect(find.textContaining('رح نشيل الإيميل من حسابك'), findsOneWidget);
    await confirm(tester, 'secret1');

    expect(account.profileCalls, [
      {'name': null, 'email': '', 'current_password': 'secret1'},
    ]);
    expect(app.container.read(sessionProvider).user!.hasEmail, isFalse);
    // Back on Profile, which now offers to add one.
    expect(find.text('أضف إيميل'), findsOneWidget);
  });

  testWidgets('without an email: a name saves alone, and one can be added', (
    tester,
  ) async {
    final noEmail = user.copyWith(clearEmail: true);
    final account = FakeAccountRepository(
      profileAnswers: [
        noEmail.copyWith(name: 'Omar Haddad'),
        user,
      ],
    );
    await open(tester, account, who: noEmail);
    expect(saveButton(tester).onPressed, isNull);
    await tester.enterText(field('الاسم الكامل'), 'Omar Haddad');
    await tester.pump();
    await tapSave(tester);
    expect(find.byType(ConfirmPasswordDialog), findsNothing);
    expect(account.profileCalls.single['email'], isNull);
    // Let the toast go.
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('أضف إيميل'));
    await tester.pumpAndSettle();
    await tester.enterText(field('البريد الإلكتروني'), 'omar@example.com');
    await tester.pump();
    await tapSave(tester);
    expect(
      find.text('عشان تضيف الإيميل، اكتب كلمة السر الحالية.'),
      findsOneWidget,
    );
    await confirm(tester, 'secret1');
    expect(account.profileCalls.last, {
      'name': null,
      'email': 'omar@example.com',
      'current_password': 'secret1',
    });
    expect(find.text('أضف إيميل'), findsNothing);
  });

  testWidgets('wrong_password stays in the dialog, and clears on typing', (
    tester,
  ) async {
    final account = FakeAccountRepository(
      profileAnswers: [
        const ApiException(errorCode: 'wrong_password', statusCode: 403),
        user.copyWith(email: 'omar@new.jo'),
      ],
    );
    await open(tester, account);
    await tester.enterText(field('البريد الإلكتروني'), 'omar@new.jo');
    await tester.pump();
    await tapSave(tester);
    await confirm(tester, 'nope');

    expect(find.byType(ConfirmPasswordDialog), findsOneWidget);
    expect(find.text('كلمة السر غلط'), findsOneWidget);

    await confirm(tester, 'secret1');
    expect(find.byType(ConfirmPasswordDialog), findsNothing);
    expect(account.profileCalls, hasLength(2));
    expect(find.byType(EditAccountPage), findsNothing);
  });

  testWidgets('too_many_attempts shows the minutes left', (tester) async {
    final account = FakeAccountRepository(
      profileAnswers: [
        const ApiException(
          errorCode: 'too_many_attempts',
          statusCode: 429,
          data: {'retry_after': 600},
        ),
      ],
    );
    await open(tester, account);
    await tester.enterText(field('البريد الإلكتروني'), 'omar@new.jo');
    await tester.pump();
    await tapSave(tester);
    await confirm(tester, 'secret1');

    expect(find.byType(ConfirmPasswordDialog), findsOneWidget);
    expect(find.textContaining('10 دقايق'), findsOneWidget);
    final button = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'تأكيد'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('email_taken closes the dialog and shows on the field', (
    tester,
  ) async {
    final account = FakeAccountRepository(
      profileAnswers: [
        const ApiException(errorCode: 'email_taken', statusCode: 409),
      ],
    );
    final (app, _) = await open(tester, account);
    await tester.enterText(field('البريد الإلكتروني'), 'taken@example.com');
    await tester.pump();
    await tapSave(tester);
    await confirm(tester, 'secret1');

    expect(find.byType(ConfirmPasswordDialog), findsNothing);
    expect(find.text('هالإيميل مستخدم بحساب ثاني'), findsOneWidget);
    expect(find.byType(EditAccountPage), findsOneWidget);
    expect(app.container.read(sessionProvider).user, user);

    // Typing clears it.
    await tester.enterText(field('البريد الإلكتروني'), 'taken2@example.com');
    await tester.pump();
    expect(find.text('هالإيميل مستخدم بحساب ثاني'), findsNothing);
  });

  testWidgets('a failure shows a notice and stays', (tester) async {
    final account = FakeAccountRepository(
      profileAnswers: [const ApiException(errorCode: 'network_error')],
    );
    await open(tester, account);
    await tester.enterText(field('الاسم الكامل'), 'Omar Haddad');
    await tester.pump();
    await tapSave(tester);

    expect(
      find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
      findsOneWidget,
    );
    expect(find.byType(EditAccountPage), findsOneWidget);
  });

  testWidgets('a double tap sends one request', (tester) async {
    final pending = Completer<User>();
    final account = FakeAccountRepository(profileAnswers: [pending]);
    await open(tester, account);
    await tester.enterText(field('الاسم الكامل'), 'Omar Haddad');
    await tester.pump();
    await tester.tap(find.text('حفظ التغييرات'));
    await tester.pump();
    expect(find.text('جاري الحفظ...'), findsOneWidget);
    await tester.tap(find.byType(AppButton).last, warnIfMissed: false);
    await tester.pump();
    expect(account.profileCalls, hasLength(1));
    pending.complete(user.copyWith(name: 'Omar Haddad'));
    await tester.pumpAndSettle();
  });

  testWidgets('the phone helper links to WhatsApp support', (tester) async {
    await open(tester, FakeAccountRepository());
    expect(
      find.textContaining('لأي مساعدة تواصل معنا على', findRichText: true),
      findsOneWidget,
    );
    final text = tester.widget<RichText>(
      find.byWidgetPredicate(
        (w) =>
            w is RichText &&
            w.text.toPlainText().contains('لأي مساعدة تواصل معنا على'),
      ),
    );
    TapGestureRecognizer? recognizer;
    text.text.visitChildren((span) {
      if (span is TextSpan && span.recognizer is TapGestureRecognizer) {
        recognizer = span.recognizer! as TapGestureRecognizer;
      }
      return true;
    });
    expect(recognizer?.onTap, isNotNull);
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('edit account, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(
          tester,
          FakeAccountRepository(),
          editLabel: locale.languageCode == 'ar'
              ? 'تعديل الحساب'
              : 'Edit account',
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.2_edit_account', locale)),
        );
      });

      testWidgets('edit account without an email, ${locale.languageCode}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(
          tester,
          FakeAccountRepository(),
          who: user.copyWith(clearEmail: true),
          editLabel: locale.languageCode == 'ar'
              ? 'تعديل الحساب'
              : 'Edit account',
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.2_edit_account_no_email', locale)),
        );
      });
    }
  });
}

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);
