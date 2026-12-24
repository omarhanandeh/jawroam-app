import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/match_hint.dart';
import 'package:jawroam_app/core/widgets/password_strength_meter.dart';
import 'package:jawroam_app/core/widgets/rule_chip.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/reset_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

Finder get _password => find.byType(TextField).at(0);
Finder get _confirmation => find.byType(TextField).at(1);
Finder get _save => find.widgetWithText(AppButton, 'حفظ كلمة السر');

AppButton _button(WidgetTester tester) => tester.widget<AppButton>(_save);

String _top(TestApp app) => app.router.state.uri.toString();

PasswordReset _reset(String phone) => PasswordReset(
  phone: phone,
  token: const ResetToken(token: 'rt-1', expiresIn: 900),
);

const _user = User(
  id: 42,
  name: 'Omar Ali',
  initials: 'OA',
  email: 'omar@example.com',
  phone: '+962791234567',
  phoneVerified: true,
  locale: 'ar',
  createdAt: null,
);

/// Records `resetPassword` calls, answering from [answers] in order (an
/// [AuthResult] to return, or an error to throw).
class _ResetFake extends FakeAuthRepository {
  _ResetFake(this.answers);

  final List<Object> answers;
  final List<({String phone, String resetToken, String password})> calls = [];

  @override
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  }) async {
    calls.add((phone: phone, resetToken: resetToken, password: password));
    final next = answers.removeAt(0);
    if (next is AuthResult) return next;
    throw next;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Login → 10.2 → 10.3, as after a right code on 10.1.2 (which replaces
  /// itself with 10.3).
  Future<TestApp> open(
    WidgetTester tester, {
    String phone = '+962791234567',
    AuthRepository? repository,
  }) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: _config,
      overrides: [
        ...noOrdersOverrides,
        if (repository != null)
          authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await app.go('/auth/login?from=%2Fesims');
    app.router.push('/auth/forgot?from=%2Fesims');
    await tester.pumpAndSettle();
    app.container.read(passwordResetProvider.notifier).set(_reset(phone));
    app.router.push('/auth/reset-password?from=%2Fesims');
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordPage), findsOneWidget);
    return app;
  }

  Future<void> fill(
    WidgetTester tester,
    String password, [
    String? confirmation,
  ]) async {
    await tester.enterText(_password, password);
    await tester.enterText(_confirmation, confirmation ?? password);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(_save);
    await tester.tap(_save);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the frame content; Save is never disabled', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('كلمة سر جديدة'), findsOneWidget);
    expect(find.text('اختار كلمة سر قوية ما استخدمتها قبل'), findsOneWidget);
    expect(find.text('كلمة السر الجديدة'), findsOneWidget);
    expect(find.text('تأكيد كلمة السر'), findsOneWidget);
    expect(find.byType(PasswordStrengthMeter), findsOneWidget);
    expect(find.byType(PasswordRulesBox), findsOneWidget);
    expect(find.text('شروط كلمة السر:'), findsOneWidget);
    expect(find.text('محتاج مساعدة؟'), findsOneWidget);
    expect(
      tester
          .widget<WhatsAppSupportCard>(find.byType(WhatsAppSupportCard))
          .raised,
      isTrue,
    );
    expect(_button(tester).onPressed, isNotNull);
  });

  testWidgets('Save with fields missing or wrong says what each one needs', (
    tester,
  ) async {
    final fake = _ResetFake([]);
    await open(tester, repository: fake);
    await save(tester);
    expect(find.text('اكتب كلمة السر الجديدة'), findsOneWidget);
    expect(find.text('اكتب كلمة السر مرة ثانية للتأكيد'), findsOneWidget);

    await fill(tester, 'abcdefghij', 'abcdefghi');
    expect(
      find.text('كلمة السر لازم تكون 8 أحرف على الأقل وفيها رقم'),
      findsOneWidget,
    );
    // Once, under the field: the live match line steps aside.
    expect(find.text('كلمتين السر مش متطابقات'), findsOneWidget);
    expect(find.byType(MatchHint), findsNothing);

    await fill(tester, 'Secret123!');
    expect(find.textContaining('لازم تكون 8 أحرف'), findsNothing);
    expect(find.text('كلمتين السر متطابقات'), findsOneWidget);
    expect(fake.calls, isEmpty);
  });

  testWidgets('the meter, the rules chip and the match line follow typing', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(_password, 'abc');
    await tester.pump();
    expect(find.text('ضعيفة'), findsOneWidget);
    expect(tester.widget<RuleChip>(find.byType(RuleChip)).met, isFalse);

    await tester.enterText(_password, 'Secret123!');
    await tester.pump();
    expect(find.text('قوية'), findsOneWidget);
    expect(tester.widget<RuleChip>(find.byType(RuleChip)).met, isTrue);

    await tester.enterText(_confirmation, 'Secret12');
    await tester.pump();
    expect(find.text('كلمتين السر مش متطابقات'), findsOneWidget);

    await tester.enterText(_confirmation, 'Secret123!');
    await tester.pump();
    expect(find.text('كلمتين السر متطابقات'), findsOneWidget);
  });

  testWidgets('a password without a number isn\'t sent', (tester) async {
    final fake = _ResetFake([]);
    await open(tester, repository: fake);
    await fill(tester, 'abcdefghij');
    expect(find.text('كلمتين السر متطابقات'), findsOneWidget);
    await save(tester);
    expect(
      find.text('كلمة السر لازم تكون 8 أحرف على الأقل وفيها رقم'),
      findsOneWidget,
    );
    expect(fake.calls, isEmpty);
  });

  testWidgets('mock: saving signs in and goes to `from`, with a toast', (
    tester,
  ) async {
    final app = await open(tester);
    await fill(tester, 'newpass123');
    await tester.ensureVisible(_save);
    await tester.tap(_save);
    await tester.pump();
    await tester.pump();
    expect(find.text('انحفظت كلمة السر الجديدة'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(app.container.read(sessionProvider), isA<SessionSignedIn>());
    expect(app.container.read(passwordResetProvider), isNull);
    expect(app.location, '/esims');
    expect(find.byType(ResetPasswordPage), findsNothing);
  });

  testWidgets('sends the phone, the token and the password', (tester) async {
    final repository = _ResetFake([
      const AuthResult(token: 'tok', user: _user),
    ]);
    await open(tester, repository: repository);
    await fill(tester, 'newpass123');
    await save(tester);
    expect(repository.calls.single, (
      phone: '+962791234567',
      resetToken: 'rt-1',
      password: 'newpass123',
    ));
  });

  testWidgets('invalid_reset_token goes back to 10.2 with a message', (
    tester,
  ) async {
    // The mock refuses the token for 790000005.
    final app = await open(tester, phone: '+962790000005');
    await fill(tester, 'newpass123');
    await save(tester);

    expect(find.byType(ResetPasswordPage), findsNothing);
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    expect(_top(app), '/auth/forgot?from=%2Fesims');
    expect(
      find.text('خلصت مهلة تغيير كلمة السر، اطلب رمز جديد'),
      findsOneWidget,
    );
    expect(app.container.read(passwordResetProvider), isNull);
    expect(app.container.read(sessionProvider), isNot(isA<SessionSignedIn>()));
  });

  testWidgets('without a reset token it opens 10.2 with a message', (
    tester,
  ) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      overrides: noOrdersOverrides,
      config: _config,
    );
    await app.go('/auth/reset-password?from=%2Fesims');
    await tester.pumpAndSettle();
    expect(app.location, '/auth/forgot?from=%2Fesims');
    expect(
      find.text('اطلب رمز تحقق جديد عشان تغيّر كلمة السر'),
      findsOneWidget,
    );
  });

  testWidgets('a password error goes on the field and clears on edit', (
    tester,
  ) async {
    final repository = _ResetFake([
      const ApiException(
        errorCode: ApiErrorCode.validationFailed,
        statusCode: 422,
        message: 'The given data was invalid.',
        errors: {
          'password': ['كلمة السر لازم تكون 8 أحرف أو أكثر.'],
        },
      ),
    ]);
    await open(tester, repository: repository);
    await fill(tester, 'newpass123');
    await save(tester);
    expect(find.text('كلمة السر لازم تكون 8 أحرف أو أكثر.'), findsOneWidget);
    expect(find.text('The given data was invalid.'), findsNothing);

    await tester.enterText(_password, 'newpass1234');
    await tester.pump();
    expect(find.text('كلمة السر لازم تكون 8 أحرف أو أكثر.'), findsNothing);
  });

  testWidgets('offline shows a notice and keeps the form', (tester) async {
    final repository = _ResetFake([
      const ApiException(
        errorCode: ApiErrorCode.networkError,
        statusCode: null,
      ),
    ]);
    final app = await open(tester, repository: repository);
    await fill(tester, 'newpass123');
    await save(tester);
    expect(find.byType(ResetPasswordPage), findsOneWidget);
    expect(_button(tester).onPressed, isNotNull);
    expect(app.container.read(passwordResetProvider), isNotNull);
    expect(
      find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
      findsOneWidget,
    );
  });

  testWidgets('back returns to 10.2', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
  });

  testWidgets('English is left to right', (tester) async {
    SharedPreferences.setMockInitialValues({LocaleNotifier.key: 'en'});
    await open(tester);
    expect(find.text('New password'), findsNWidgets(2));
    expect(find.text('Save password'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ResetPasswordPage))),
      TextDirection.ltr,
    );
  });
}
