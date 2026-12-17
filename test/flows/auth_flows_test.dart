// T-R.2 flows: sign up → OTP → signed in, and forgot → OTP → reset →
// signed in, on the mock API from the screen a guest starts on.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/otp_method_sheet.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/auth/presentation/reset_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_session_store.dart';
import '../helpers/test_app.dart';
import 'flow_helpers.dart';

Finder get _otp => find.byKey(const ValueKey('otpField'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// A guest opens حسابي and taps "تسجيل الدخول" on its prompt.
  Future<(TestApp, MemorySessionStore)> openLoginFromAccount(
    WidgetTester tester,
  ) async {
    usePhoneScreen(tester);
    final store = MemorySessionStore();
    final app = await pumpTestApp(tester, store: store);
    await tapAndSettle(tester, find.text('حسابي'));
    expect(find.byType(GuestLoginPrompt), findsOneWidget);
    await tapAndSettle(tester, button('تسجيل الدخول'));
    expect(find.byType(LoginPage), findsOneWidget);
    expect(top(app), '/auth/login?from=%2Faccount');
    return (app, store);
  }

  testWidgets('sign up → OTP → signed in, back on حسابي', (tester) async {
    final (app, store) = await openLoginFromAccount(tester);

    await tapAndSettle(tester, find.text('أنشئ حساب جديد'));
    expect(find.byType(RegisterPage), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Lina Haddad');
    await tester.enterText(fields.at(1), 'lina@example.com');
    await tester.enterText(fields.at(2), '0795550101');
    await tester.enterText(fields.at(3), 'travel2026');
    await tester.enterText(fields.at(4), 'travel2026');
    await tapAndSettle(tester, find.byType(Checkbox));
    await tapAndSettle(tester, button('إنشاء حساب'));

    // 10.1.1: the number, and WhatsApp as the default channel.
    expect(find.byType(OtpMethodSheet), findsOneWidget);
    expect(find.text('+962 79 555 0101'), findsOneWidget);
    await tapAndSettle(tester, button('أرسل الرمز'));

    // 10.1.2: a wrong code first, then the right one.
    expect(find.byType(VerifyOtpPage), findsOneWidget);
    expect(top(app), '/auth/verify?purpose=register&from=%2Faccount');
    await tester.enterText(_otp, '000000');
    await tapAndSettle(tester, button('تأكيد'));
    expect(find.byType(VerifyOtpPage), findsOneWidget);
    expect(app.container.read(sessionProvider).isSignedIn, isFalse);

    await tester.enterText(_otp, '482913');
    await tapAndSettle(tester, button('تأكيد'));

    final session = app.container.read(sessionProvider);
    expect(session.isSignedIn, isTrue);
    expect(session.user!.name, 'Lina Haddad');
    expect(session.user!.phone, '+962795550101');
    expect(store.saved, isNotNull, reason: 'the session is stored');
    expect(app.location, '/account');
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byType(GuestLoginPrompt), findsNothing);
    expect(find.text('Lina Haddad'), findsWidgets);

    // The account now exists: signing up again with it is refused.
    await app.container.read(sessionProvider.notifier).signOut();
    await settle(tester);
    await app.go('/auth/register');
    final again = find.byType(TextField);
    await tester.enterText(again.at(0), 'Lina Haddad');
    await tester.enterText(again.at(1), 'lina2@example.com');
    await tester.enterText(again.at(2), '0795550101');
    await tester.enterText(again.at(3), 'travel2026');
    await tester.enterText(again.at(4), 'travel2026');
    await tapAndSettle(tester, find.byType(Checkbox));
    await tapAndSettle(tester, button('إنشاء حساب'));
    expect(find.byType(OtpMethodSheet), findsNothing);
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets('forgot → OTP → reset → signed in, back on حسابي', (
    tester,
  ) async {
    final (app, store) = await openLoginFromAccount(tester);

    await tapAndSettle(tester, find.text('نسيت كلمة السر؟'));
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '0791234567');
    await tester.pump();
    await tapAndSettle(tester, button('متابعة'));

    expect(find.byType(OtpMethodSheet), findsOneWidget);
    await tapAndSettle(tester, button('أرسل الرمز'));

    expect(find.byType(VerifyOtpPage), findsOneWidget);
    expect(top(app), '/auth/verify?purpose=reset&from=%2Faccount');
    await tester.enterText(_otp, '123456');
    await tapAndSettle(tester, button('تأكيد'));

    // 10.3 replaces 10.1.2.
    expect(find.byType(ResetPasswordPage), findsOneWidget);
    expect(find.byType(VerifyOtpPage), findsNothing);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'newpass123');
    await tester.enterText(fields.at(1), 'newpass123');
    await tester.pump();
    await tester.tap(button('حفظ كلمة السر'));
    await tester.pump();
    await tester.pump();
    expect(find.text('انحفظت كلمة السر الجديدة'), findsOneWidget);
    await settle(tester);

    final session = app.container.read(sessionProvider);
    expect(session.isSignedIn, isTrue);
    expect(session.user!.phone, '+962791234567');
    expect(store.saved, isNotNull);
    expect(app.location, '/account');
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byType(GuestLoginPrompt), findsNothing);
  });
}
