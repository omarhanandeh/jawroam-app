import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/auth/presentation/otp_method_sheet.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_controller.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

Finder get _phone => find.byType(TextField).first;
Finder get _continue => find.widgetWithText(AppButton, 'متابعة');
Finder get _sendCode => find.widgetWithText(AppButton, 'أرسل الرمز');

AppButton _button(WidgetTester tester) => tester.widget<AppButton>(_continue);

String _top(TestApp app) => app.router.state.uri.toString();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Login, then "نسيت كلمة السر؟", so 10.2 has login under it.
  Future<TestApp> open(
    WidgetTester tester, {
    RemoteAppConfig config = _config,
  }) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: config);
    await app.go('/auth/login?from=%2Fesims');
    await tester.tap(find.text('نسيت كلمة السر؟'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    return app;
  }

  /// Types [phone], taps Continue and waits for the sheet.
  Future<void> openSheet(
    WidgetTester tester, {
    String phone = '0791234567',
  }) async {
    await tester.enterText(_phone, phone);
    await tester.pump();
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(OtpMethodSheet), findsOneWidget);
  }

  void expectPhoneFocused(WidgetTester tester) {
    final field = tester.widget<TextField>(_phone);
    expect(field.focusNode!.hasFocus, isTrue);
    final text = field.controller!;
    expect(text.selection.start, 0);
    expect(text.selection.end, text.text.length);
  }

  testWidgets('login opens it with `from`; it shows the frame content', (
    tester,
  ) async {
    final app = await open(tester);
    expect(_top(app), '/auth/forgot?from=%2Fesims');
    expect(find.text('نسيت كلمة السر؟'), findsOneWidget);
    expect(find.text('دخّل رقم هاتفك وبنبعتلك رمز تحقق'), findsOneWidget);
    expect(find.text('رقم الهاتف'), findsOneWidget);
    expect(find.text('رجوع لتسجيل الدخول'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('forgotLockBadge'))),
      const Size(80, 80),
    );
    expect(find.text('محتاج مساعدة؟'), findsOneWidget);
    expect(find.text('فريقنا متاح 24/7 على واتساب'), findsOneWidget);
    expect(find.text('تواصل معنا'), findsOneWidget);
  });

  testWidgets('Continue without a valid Jordanian number says so', (
    tester,
  ) async {
    await open(tester);
    expect(_button(tester).onPressed, isNotNull, reason: 'never disabled');

    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.text('اكتب رقم موبايلك'), findsOneWidget);
    expect(find.byType(OtpMethodSheet), findsNothing);

    await tester.enterText(_phone, '07912');
    await tester.pump();
    expect(
      find.text('دخّل رقم موبايل أردني صحيح، مثل 79 123 4567'),
      findsOneWidget,
    );
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(OtpMethodSheet), findsNothing);

    await tester.enterText(_phone, '0791234567');
    await tester.pump();
    expect(find.textContaining('دخّل رقم موبايل'), findsNothing);
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(OtpMethodSheet), findsOneWidget);
  });

  testWidgets('the help row is hidden without a support URL', (tester) async {
    await open(tester, config: RemoteAppConfig.defaults);
    expect(find.byType(WhatsAppSupportCard), findsOneWidget);
    expect(find.text('محتاج مساعدة؟'), findsNothing);
  });

  testWidgets('"رجوع لتسجيل الدخول" and the top bar go back to login', (
    tester,
  ) async {
    final app = await open(tester);
    await tester.tap(find.text('رجوع لتسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsNothing);
    expect(_top(app), '/auth/login?from=%2Fesims');

    await tester.tap(find.text('نسيت كلمة السر؟'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('opened directly, back opens login with `from`', (tester) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _config);
    await app.go('/auth/forgot?from=%2Fesims');
    await tester.tap(find.text('رجوع لتسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(app.location, '/auth/login?from=%2Fesims');
  });

  testWidgets('Continue opens the sheet with both channels for reset', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    final sheet = tester.widget<OtpMethodSheet>(find.byType(OtpMethodSheet));
    expect(sheet.request.purpose, OtpPurpose.reset);
    expect(sheet.request.phone, '+962791234567');
    expect(sheet.request.channels, [OtpChannel.whatsapp, OtpChannel.sms]);
    expect(find.byType(SelectableOptionCard), findsNWidgets(2));
  });

  testWidgets('mock flow: sheet → 10.1.2 (reset) → 10.3 with the token', (
    tester,
  ) async {
    final app = await open(tester);
    await openSheet(tester);
    await tester.tap(_sendCode);
    await tester.pumpAndSettle();

    expect(find.byType(VerifyOtpPage), findsOneWidget);
    expect(_top(app), '/auth/verify?purpose=reset&from=%2Fesims');
    final challenge = app.container.read(otpChallengeProvider)!;
    expect(challenge.purpose, OtpPurpose.reset);
    expect(challenge.phone, '+962791234567');

    await tester.enterText(find.byKey(const ValueKey('otpField')), '123456');
    await tester.pump();
    await tester.tap(find.widgetWithText(AppButton, 'تأكيد'));
    await tester.pumpAndSettle();

    expect(_top(app), '/auth/reset-password?from=%2Fesims');
    expect(app.container.read(passwordResetProvider)?.phone, '+962791234567');
  });

  testWidgets('"تعديل" on the sheet focuses the phone, text selected', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await tester.tap(find.text('تعديل'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpMethodSheet), findsNothing);
    expectPhoneFocused(tester);
  });

  testWidgets('"تعديل" on 10.1.2 comes back with the phone focused', (
    tester,
  ) async {
    await open(tester);
    await openSheet(tester);
    await tester.tap(_sendCode);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('verifyPhonePill')));
    await tester.pumpAndSettle();
    expect(find.byType(VerifyOtpPage), findsNothing);
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    expectPhoneFocused(tester);
  });

  testWidgets('closing the sheet leaves the form as it was', (tester) async {
    await open(tester);
    await openSheet(tester);
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpMethodSheet), findsNothing);
    expect(tester.widget<TextField>(_phone).controller!.text, '79 123 4567');
    expect(_button(tester).onPressed, isNotNull);
  });

  group('account_not_found', () {
    const message = 'ما لقينا حساب بهالرقم. تأكد من الرقم أو اعمل حساب جديد.';
    final create = find.widgetWithText(AppButton, 'أنشئ حساب');

    Future<void> refuse(WidgetTester tester) async {
      await openSheet(tester, phone: '790000007');
      await tester.tap(_sendCode);
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
      expect(find.text(message), findsOneWidget);
    }

    testWidgets('shows on the form; editing the phone clears it', (
      tester,
    ) async {
      final app = await open(tester);
      await refuse(tester);
      expect(create, findsOneWidget);
      expect(app.container.read(otpChallengeProvider), isNull);
      await tester.enterText(_phone, '791234567');
      await tester.pump();
      expect(find.text(message), findsNothing);
      expect(create, findsNothing);
    });

    testWidgets('"Create account" opens sign-up with the phone; back returns '
        'here', (tester) async {
      final app = await open(tester);
      await refuse(tester);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(_top(app), '/auth/register?from=%2Fesims');
      expect(find.text('79 000 0007'), findsOneWidget);
      await tester.tap(find.byTooltip('رجوع'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
    });

    testWidgets('sign-up’s "Log in" goes through to login with the phone', (
      tester,
    ) async {
      final app = await open(tester);
      await refuse(tester);
      await tester.tap(create);
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Omar Ali');
      await tester.enterText(fields.at(1), 'omar@example.com');
      await tester.enterText(fields.at(2), '790000000');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final submit = find.widgetWithText(AppButton, 'إنشاء حساب');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'سجّل دخول'));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsNothing);
      expect(find.byType(ForgotPasswordPage), findsNothing);
      expect(_top(app), '/auth/login?from=%2Fesims');
      expect(find.text('79 000 0000'), findsOneWidget);
    });

    testWidgets('signed in (from 11.4), the message has no button', (
      tester,
    ) async {
      useGoldenPhone(tester);
      final app = await pumpTestApp(
        tester,
        config: _config,
        store: MemorySessionStore(),
      );
      await app.go('/auth/login');
      await tester.enterText(find.byType(TextField).at(0), '791234567');
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.pump();
      await tester.tap(find.widgetWithText(AppButton, 'تسجيل الدخول'));
      await tester.pumpAndSettle();
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      app.router.push('/auth/forgot');
      await tester.pumpAndSettle();
      await refuse(tester);
      expect(create, findsNothing);
    });
  });

  testWidgets('English is left to right', (tester) async {
    SharedPreferences.setMockInitialValues({LocaleNotifier.key: 'en'});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _config);
    await app.go('/auth/forgot');
    expect(find.text('Forgot your password?'), findsOneWidget);
    expect(find.text('Back to login'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ForgotPasswordPage))),
      TextDirection.ltr,
    );
  });
}
