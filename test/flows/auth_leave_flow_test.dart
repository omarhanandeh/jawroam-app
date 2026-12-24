// Leaving an auth screen in the middle of its request, and going back from
// the code (10.1.2) to the form: the server has done its part by then, so
// the app must finish its own (sign in, keep the code) instead of dropping
// the answer, and a code that still works isn't sent again (API.md §4.3).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_top_bar.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/otp_method_sheet.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/auth/presentation/reset_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_session_store.dart';
import '../helpers/test_app.dart';
import 'flow_helpers.dart';

Finder get _otp => find.byKey(const ValueKey('otpField'));

/// The mock API, with calls that can be held until the test lets them go,
/// and a count of the codes sent.
class _Auth implements AuthRepository {
  _Auth(this.inner);

  final AuthRepository inner;

  /// Completed by the test to let the next held call answer.
  Completer<void>? hold;
  int sends = 0;
  int registers = 0;
  int verifies = 0;

  Future<T> _held<T>(Future<T> Function() call) async {
    final result = await call();
    final wait = hold;
    if (wait != null) {
      hold = null;
      await wait.future;
    }
    return result;
  }

  @override
  Future<Me> me({bool quiet = false}) => inner.me(quiet: quiet);

  @override
  Future<void> logout() => inner.logout();

  @override
  Future<RegisterCheck> register(RegistrationDraft draft) {
    registers++;
    return inner.register(draft);
  }

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) {
    sends++;
    return _held(
      () => inner.sendOtp(phone: phone, purpose: purpose, channel: channel),
    );
  }

  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) {
    verifies++;
    return _held(
      () => inner.verifyOtp(
        phone: phone,
        code: code,
        purpose: purpose,
        draft: draft,
      ),
    );
  }

  @override
  Future<AuthResult> login({required String phone, required String password}) =>
      _held(() => inner.login(phone: phone, password: password));

  @override
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  }) => _held(
    () => inner.resetPassword(
      phone: phone,
      resetToken: resetToken,
      password: password,
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late _Auth auth;
  late DateTime now;

  Future<TestApp> start(WidgetTester tester, String location) async {
    usePhoneScreen(tester);
    now = DateTime.utc(2026, 12, 24, 10);
    final app = await pumpTestApp(
      tester,
      store: MemorySessionStore(),
      overrides: [
        otpClockProvider.overrideWith(
          (ref) =>
              () => now,
        ),
        authRepositoryProvider.overrideWith(
          (ref) => auth = _Auth(
            MockAuthRepository(
              ref.watch(mockFixturesProvider),
              signedInPhone: () => ref.read(sessionProvider).user?.phone,
            ),
          ),
        ),
      ],
    );
    // Created now, so [auth] is this app's (providers are lazy).
    app.container.read(authRepositoryProvider);
    await app.go('/store');
    unawaited(app.router.push(location));
    await settle(tester);
    return app;
  }

  Future<void> fillSignUp(
    WidgetTester tester, {
    String email = 'lina@example.com',
    String phone = '0795550101',
  }) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Lina Haddad');
    await tester.enterText(fields.at(1), email);
    await tester.enterText(fields.at(2), phone);
    await tester.enterText(fields.at(3), 'travel2026');
    await tester.enterText(fields.at(4), 'travel2026');
    await tester.pump();
  }

  /// 10.1 filled and sent, the sheet's code sent: 10.1.2 is open.
  Future<TestApp> signUpToCode(WidgetTester tester) async {
    final app = await start(tester, '/auth/register');
    await fillSignUp(tester);
    await tapAndSettle(tester, find.byType(Checkbox));
    await tapAndSettle(tester, button('إنشاء حساب'));
    await tapAndSettle(tester, button('أرسل الرمز'));
    expect(find.byType(VerifyOtpPage), findsOneWidget);
    expect(auth.sends, 1);
    return app;
  }

  group('leaving in the middle of a request', () {
    testWidgets('sign-up: back is blocked while the code is checked, and the '
        'account is signed in', (tester) async {
      final app = await signUpToCode(tester);
      final hold = auth.hold = Completer<void>();
      await tester.enterText(_otp, '482913');
      await tester.pump();
      await tester.tap(button('تأكيد'));
      await settle(tester);
      expect(auth.verifies, 1);

      // The system back and the bar's arrow do nothing meanwhile.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(VerifyOtpPage), findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await settle(tester);
      expect(find.byType(VerifyOtpPage), findsOneWidget);

      hold.complete();
      await settle(tester);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      expect(find.byType(VerifyOtpPage), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sign-up: a page torn down mid-check still ends signed in', (
      tester,
    ) async {
      final app = await signUpToCode(tester);
      final hold = auth.hold = Completer<void>();
      await tester.enterText(_otp, '482913');
      await tester.pump();
      await tester.tap(button('تأكيد'));
      await settle(tester);
      // Something else replaces the whole stack (a tapped push, a link).
      app.router.go('/store');
      await settle(tester);
      expect(find.byType(VerifyOtpPage), findsNothing);

      hold.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
      final session = app.container.read(sessionProvider);
      expect(session.isSignedIn, isTrue);
      expect(session.user!.phone, '+962795550101');
    });

    testWidgets('login: leaving during the request still signs in', (
      tester,
    ) async {
      final app = await start(tester, '/auth/login');
      expect(find.byType(LoginPage), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '0791234567');
      await tester.enterText(fields.at(1), 'password123');
      await tester.pump();
      final hold = auth.hold = Completer<void>();
      await tester.tap(button('تسجيل الدخول'));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(LoginPage), findsNothing);
      expect(app.container.read(sessionProvider).isSignedIn, isFalse);

      hold.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
    });

    testWidgets('reset: leaving while the password is saved still signs in', (
      tester,
    ) async {
      final app = await start(tester, '/auth/forgot');
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '0791234567');
      await tester.pump();
      await tapAndSettle(tester, button('متابعة'));
      await tapAndSettle(tester, button('أرسل الرمز'));
      await tester.enterText(_otp, '123456');
      await tapAndSettle(tester, button('تأكيد'));
      expect(find.byType(ResetPasswordPage), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'newpass123');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.pump();
      final hold = auth.hold = Completer<void>();
      await tester.tap(button('حفظ كلمة السر'));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(ResetPasswordPage), findsNothing);

      // The server changed the password and ended the other sessions.
      hold.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
    });

    testWidgets('the sheet: a code sent while it closes is kept, and the '
        'next submit opens 10.1.2 without sending another', (tester) async {
      await start(tester, '/auth/register');
      await fillSignUp(tester);
      await tapAndSettle(tester, find.byType(Checkbox));
      await tapAndSettle(tester, button('إنشاء حساب'));
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      final hold = auth.hold = Completer<void>();
      await tester.tap(button('أرسل الرمز'));
      await settle(tester);

      // Back waits for the send…
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      // …but a drag still closes the sheet.
      Navigator.of(
        tester.element(find.byType(OtpMethodSheet)),
        rootNavigator: true,
      ).pop();
      await settle(tester);
      expect(find.byType(OtpMethodSheet), findsNothing);

      hold.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(VerifyOtpPage), findsNothing);

      await tapAndSettle(tester, button('إنشاء حساب'));
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(find.byType(VerifyOtpPage), findsOneWidget);
      expect(auth.sends, 1);
    });
  });

  group('back from the code to the form', () {
    testWidgets('submitting again opens 10.1.2 with the same code: nothing '
        'is sent', (tester) async {
      final app = await signUpToCode(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(RegisterPage), findsOneWidget);

      // A corrected name or email is checked again, but the code stands.
      await tester.enterText(find.byType(TextField).at(1), 'lina2@example.com');
      await tester.pump();
      await tapAndSettle(tester, button('إنشاء حساب'));
      expect(auth.registers, 2);
      expect(auth.sends, 1);
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(find.byType(VerifyOtpPage), findsOneWidget);

      await tester.enterText(_otp, '482913');
      await tapAndSettle(tester, button('تأكيد'));
      final session = app.container.read(sessionProvider);
      expect(session.isSignedIn, isTrue);
      expect(session.user!.email, 'lina2@example.com');
    });

    testWidgets('a changed phone gets its own code', (tester) async {
      await signUpToCode(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.enterText(find.byType(TextField).at(2), '0795550202');
      await tester.pump();
      await tapAndSettle(tester, button('إنشاء حساب'));
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      expect(find.text('+962 79 555 0202'), findsOneWidget);
      expect(auth.sends, 1);
    });

    testWidgets('an expired code is sent again', (tester) async {
      await signUpToCode(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      // The code lives 5 minutes.
      now = now.add(const Duration(minutes: 5));
      await tapAndSettle(tester, button('إنشاء حساب'));
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      expect(auth.sends, 1);
    });

    testWidgets('forgot password: the same code is offered again too', (
      tester,
    ) async {
      await start(tester, '/auth/forgot');
      await tester.enterText(find.byType(TextField).first, '0791234567');
      await tester.pump();
      await tapAndSettle(tester, button('متابعة'));
      await tapAndSettle(tester, button('أرسل الرمز'));
      expect(find.byType(VerifyOtpPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
      await tapAndSettle(tester, button('متابعة'));
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(find.byType(VerifyOtpPage), findsOneWidget);
      expect(auth.sends, 1);
    });
  });

  group('reusableChallenge', () {
    final sentAt = DateTime.utc(2026, 12, 24, 10);
    const result = OtpSendResult(
      phone: '+962795550101',
      channel: OtpChannel.sms,
      expiresIn: 300,
      resendCooldown: 60,
      sendsRemaining: 3,
      blockedUntil: null,
    );
    final challenge = OtpChallenge(
      purpose: OtpPurpose.register,
      phone: '+962795550101',
      requestedChannel: OtpChannel.sms,
      result: result,
      sentAt: sentAt,
    );
    const request = OtpSendRequest(
      phone: '+962795550101',
      purpose: OtpPurpose.register,
      offerWhatsapp: true,
    );

    test('the same phone and purpose, while the code can be typed', () {
      expect(reusableChallenge(challenge, request, sentAt), challenge);
      expect(
        reusableChallenge(
          challenge,
          request,
          sentAt.add(const Duration(minutes: 4)),
        ),
        challenge,
      );
    });

    test('not once it has expired, or is about to', () {
      for (final after in const [
        Duration(minutes: 4, seconds: 31),
        Duration(minutes: 5),
        Duration(hours: 1),
      ]) {
        expect(
          reusableChallenge(challenge, request, sentAt.add(after)),
          isNull,
          reason: '$after',
        );
      }
    });

    test('not for another phone or purpose, or with none', () {
      expect(reusableChallenge(null, request, sentAt), isNull);
      expect(
        reusableChallenge(
          challenge,
          const OtpSendRequest(
            phone: '+962795550202',
            purpose: OtpPurpose.register,
            offerWhatsapp: true,
          ),
          sentAt,
        ),
        isNull,
      );
      expect(
        reusableChallenge(
          challenge,
          OtpSendRequest.reset('+962795550101'),
          sentAt,
        ),
        isNull,
      );
    });
  });
}
