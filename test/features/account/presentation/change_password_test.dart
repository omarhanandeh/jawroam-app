// Change password (11.4): the button waits for valid fields,
// `wrong_password`, `password_unchanged` and `too_many_attempts`, the
// success dialog back to the account with the user still signed in, the
// "Forgot password?" link to 10.2 while signed in, and golden images
// matching Stitch 11.4.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/account/presentation/change_password_page.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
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

  Future<TestApp> open(
    WidgetTester tester,
    FakeAccountRepository account, {
    String menuLabel = 'تغيير كلمة المرور',
  }) async {
    final app = await pumpTestApp(
      tester,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            meAnswers: [
              for (var i = 0; i < 2; i++)
                Me(user: user, esims: EsimCounts.zero),
            ],
          ),
        ),
        ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
      ],
    );
    await app.go('/account');
    await tester.ensureVisible(find.text(menuLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(menuLabel));
    await tester.pumpAndSettle();
    expect(find.byType(ChangePasswordPage), findsOneWidget);
    return app;
  }

  Finder input(int index) => find.byType(EditableText).at(index);

  AppButton saveButton(WidgetTester tester) => tester.widget<AppButton>(
    find.widgetWithText(AppButton, 'حفظ كلمة المرور'),
  );

  Future<void> fill(
    WidgetTester tester, {
    String current = 'secret123',
    String password = 'newpass123',
    String? confirmation,
  }) async {
    await tester.enterText(input(0), current);
    await tester.enterText(input(1), password);
    await tester.enterText(input(2), confirmation ?? password);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pumpAndSettle();
  }

  testWidgets('save waits for all three fields to be valid', (tester) async {
    await open(tester, FakeAccountRepository());
    expect(saveButton(tester).onPressed, isNull);

    await fill(tester, current: '');
    expect(saveButton(tester).onPressed, isNull, reason: 'no current');

    await fill(tester, password: 'short1');
    expect(saveButton(tester).onPressed, isNull, reason: 'too short');

    await fill(tester, password: 'longenough');
    expect(saveButton(tester).onPressed, isNull, reason: 'no number');

    await fill(tester, confirmation: 'newpass124');
    expect(saveButton(tester).onPressed, isNull, reason: 'no match');

    await fill(tester);
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('success shows the dialog, then back to the account, still '
      'signed in', (tester) async {
    final account = FakeAccountRepository();
    final app = await open(tester, account);
    await fill(tester);
    await save(tester);

    expect(account.passwordCalls, [
      {'current_password': 'secret123', 'password': 'newpass123'},
    ]);
    expect(find.byType(PasswordChangedDialog), findsOneWidget);
    expect(find.text('تم التحديث بنجاح!'), findsOneWidget);

    await tester.tap(find.text('رجوع للحساب'));
    await tester.pumpAndSettle();
    expect(find.byType(PasswordChangedDialog), findsNothing);
    expect(find.byType(ChangePasswordPage), findsNothing);
    expect(app.location, '/account');
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);
  });

  testWidgets('wrong_password shows on the current field', (tester) async {
    final account = FakeAccountRepository(
      passwordAnswers: [
        const ApiException(errorCode: 'wrong_password', statusCode: 403),
      ],
    );
    await open(tester, account);
    await fill(tester);
    await save(tester);

    expect(find.text('كلمة المرور الحالية غلط'), findsOneWidget);
    expect(find.byType(PasswordChangedDialog), findsNothing);

    await tester.enterText(input(0), 'secret1234');
    await tester.pump();
    expect(find.text('كلمة المرور الحالية غلط'), findsNothing);
  });

  testWidgets('password_unchanged shows on the new field', (tester) async {
    final account = FakeAccountRepository(
      passwordAnswers: [
        const ApiException(errorCode: 'password_unchanged', statusCode: 422),
      ],
    );
    await open(tester, account);
    await fill(tester);
    await save(tester);
    expect(
      find.text('كلمة المرور الجديدة لازم تكون غير الحالية'),
      findsOneWidget,
    );
  });

  testWidgets('too_many_attempts shows the minutes left', (tester) async {
    final account = FakeAccountRepository(
      passwordAnswers: [
        const ApiException(
          errorCode: 'too_many_attempts',
          statusCode: 429,
          data: {'retry_after': 600},
        ),
      ],
    );
    await open(tester, account);
    await fill(tester);
    await save(tester);
    expect(find.textContaining('10 دقايق'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('a validation error on the confirmation shows there', (
    tester,
  ) async {
    final account = FakeAccountRepository(
      passwordAnswers: [
        const ApiException(
          errorCode: 'validation_failed',
          statusCode: 422,
          errors: {
            'password_confirmation': ['التأكيد مش مطابق'],
          },
        ),
      ],
    );
    await open(tester, account);
    await fill(tester);
    await save(tester);
    expect(find.text('التأكيد مش مطابق'), findsOneWidget);
  });

  testWidgets('a double tap sends one request', (tester) async {
    final pending = Completer<void>();
    final account = FakeAccountRepository(passwordAnswers: [pending]);
    await open(tester, account);
    await fill(tester);
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pump();
    await tester.tap(find.byType(AppButton).last, warnIfMissed: false);
    await tester.pump();
    expect(account.passwordCalls, hasLength(1));
    pending.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('"Forgot password?" opens 10.2 while signed in', (tester) async {
    await open(tester, FakeAccountRepository());
    await tester.tap(find.text('نسيت كلمة المرور؟'));
    await tester.pumpAndSettle();
    final page = tester.widget<ForgotPasswordPage>(
      find.byType(ForgotPasswordPage),
    );
    expect(page.from, '/account');
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      final ar = locale.languageCode == 'ar';
      testWidgets('change password, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(
          tester,
          FakeAccountRepository(),
          menuLabel: ar ? 'تغيير كلمة المرور' : 'Change password',
        );
        await fill(tester, password: 'Jaw2026roam');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.4_change_password', locale)),
        );
      });

      testWidgets('success dialog, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(
          tester,
          FakeAccountRepository(),
          menuLabel: ar ? 'تغيير كلمة المرور' : 'Change password',
        );
        await fill(tester);
        await tester.tap(find.text(ar ? 'حفظ كلمة المرور' : 'Save password'));
        await tester.pumpAndSettle();
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.4_change_password_done', locale)),
        );
      });
    }
  });
}
