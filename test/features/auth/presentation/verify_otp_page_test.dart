import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/otp_input.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_controller.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

Finder get _code => find.byKey(const ValueKey('otpField'));
Finder get _confirm => find.widgetWithText(AppButton, 'تأكيد');
Finder get _sendCode => find.widgetWithText(AppButton, 'أرسل الرمز');

AppButton _button(WidgetTester tester) => tester.widget<AppButton>(_confirm);

String _top(TestApp app) => app.router.state.uri.toString();

/// Records `verifyOtp` and `sendOtp` calls, answering from the lists in
/// order (a value to return, or an error to throw).
class _VerifyFake extends FakeAuthRepository {
  _VerifyFake({List<Object>? verify, List<Object>? send})
    : verifyAnswers = verify ?? [],
      sendAnswers = send ?? [];

  final List<Object> verifyAnswers;
  final List<Object> sendAnswers;
  final List<
    ({String phone, String code, OtpPurpose purpose, RegistrationDraft? draft})
  >
  verifies = [];
  final List<OtpChannel> sends = [];

  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) async {
    verifies.add((phone: phone, code: code, purpose: purpose, draft: draft));
    final next = verifyAnswers.removeAt(0);
    if (next is OtpVerification) return next;
    throw next;
  }

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) async {
    sends.add(channel);
    final next = sendAnswers.removeAt(0);
    if (next is OtpSendResult) return next;
    throw next;
  }
}

OtpSendResult _sent(OtpChannel channel, {int cooldown = 60}) => OtpSendResult(
  phone: '+962791234567',
  channel: channel,
  expiresIn: 300,
  resendCooldown: cooldown,
  sendsRemaining: 3,
);

ApiException _error(
  String code, {
  int status = 422,
  Map<String, dynamic>? data,
}) => ApiException(
  errorCode: code,
  statusCode: status,
  message: 'server says $code',
  data: data,
);

const _draft = RegistrationDraft(
  name: 'Omar Ali',
  email: 'omar@example.com',
  phone: '+962791234567',
  password: 'secret123',
  acceptTerms: true,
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// The real flow on the mock API: 10.1 → 10.1.1 → 10.1.2.
  Future<TestApp> reachVerify(
    WidgetTester tester, {
    String phone = '0791234567',
    String email = 'omar@example.com',
  }) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, overrides: noOrdersOverrides);
    await app.go('/auth/register?from=%2Fesims');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Omar Ali');
    await tester.enterText(fields.at(1), email);
    await tester.enterText(fields.at(2), phone);
    await tester.enterText(fields.at(3), 'secret123');
    await tester.enterText(fields.at(4), 'secret123');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    final submit = find.widgetWithText(AppButton, 'إنشاء حساب');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.tap(_sendCode);
    await tester.pumpAndSettle();
    expect(find.byType(VerifyOtpPage), findsOneWidget);
    return app;
  }

  Future<void> confirm(WidgetTester tester, String code) async {
    await tester.enterText(_code, code);
    await tester.pump();
    await tester.ensureVisible(_confirm);
    await tester.tap(_confirm);
    await tester.pumpAndSettle();
  }

  /// The page alone over a fake repository, with a challenge (and for
  /// sign-up a draft) already in memory, as 10.1.1 leaves them.
  Future<TestApp> openWith(
    WidgetTester tester,
    AuthRepository repository, {
    OtpPurpose purpose = OtpPurpose.register,
    OtpChannel channel = OtpChannel.whatsapp,
    bool withDraft = true,
    int cooldown = 60,
  }) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      overrides: [
        ...noOrdersOverrides,
        authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final c = app.container;
    // Keep the auto-disposed draft alive until the page watches it.
    final keep = c.listen(registrationDraftProvider, (_, _) {});
    addTearDown(keep.close);
    if (withDraft) {
      c
          .read(registrationDraftProvider.notifier)
          .set(
            const SignUpDraft(
              draft: _draft,
              check: RegisterCheck(
                phone: '+962791234567',
                whatsappAvailable: true,
              ),
            ),
          );
    }
    c
        .read(otpChallengeProvider.notifier)
        .set(
          OtpChallenge(
            purpose: purpose,
            phone: '+962791234567',
            requestedChannel: channel,
            result: _sent(channel, cooldown: cooldown),
            sentAt: c.read(otpClockProvider)(),
          ),
        );
    final start = purpose == OtpPurpose.register
        ? '/auth/register?from=%2Fesims'
        : '/auth/forgot?from=%2Fesims';
    await app.go(start);
    app.router.push('/auth/verify?purpose=${purpose.wire}&from=%2Fesims');
    await tester.pumpAndSettle();
    return app;
  }

  group('layout', () {
    testWidgets('shows the Stitch 10.1.2 card', (tester) async {
      await openWith(tester, _VerifyFake());
      expect(find.text('أدخل رمز التحقق'), findsOneWidget);
      expect(find.text('بعتنالك رمز من 6 أرقام على واتساب'), findsOneWidget);
      expect(find.text('+962 79 123 4567'), findsOneWidget);
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.byType(OtpInput), findsOneWidget);
      expect(find.textContaining('إعادة الإرسال بعد'), findsOneWidget);
      expect(_button(tester).onPressed, isNotNull, reason: 'never disabled');
    });

    testWidgets('Confirm with digits missing says so and sends nothing', (
      tester,
    ) async {
      final fake = _VerifyFake();
      await openWith(tester, fake);
      await tester.tap(_confirm);
      await tester.pump();
      expect(find.text('دخّل الرمز كامل، 6 أرقام'), findsOneWidget);

      // Typing clears the line; a tap one digit short brings it back.
      await tester.enterText(_code, '12345');
      await tester.pump();
      expect(find.text('دخّل الرمز كامل، 6 أرقام'), findsNothing);
      await tester.tap(_confirm);
      await tester.pump();
      expect(find.text('دخّل الرمز كامل، 6 أرقام'), findsOneWidget);
      expect(fake.verifies, isEmpty);

      await tester.enterText(_code, '123456');
      await tester.pump();
      expect(find.text('دخّل الرمز كامل، 6 أرقام'), findsNothing);
    });

    testWidgets('an SMS code says so, and offers no SMS switch', (
      tester,
    ) async {
      await openWith(
        tester,
        _VerifyFake(),
        channel: OtpChannel.sms,
        cooldown: 0,
      );
      expect(find.text('بعتنالك رمز من 6 أرقام برسالة SMS'), findsOneWidget);
      expect(find.text('أرسل مرة ثانية'), findsOneWidget);
      expect(find.text('أرسل عبر SMS بدل واتساب'), findsNothing);
    });

    testWidgets('an unknown purpose goes to login', (tester) async {
      useGoldenPhone(tester);
      final app = await pumpTestApp(tester, overrides: noOrdersOverrides);
      await app.go('/auth/verify?purpose=nope');
      expect(app.location, '/auth/login');
    });
  });

  group('sign-up', () {
    testWidgets('the code and the whole form create the account', (
      tester,
    ) async {
      final repository = _VerifyFake(
        verify: [
          const OtpVerifiedRegister(AuthResult(token: '12|abc', user: _user)),
        ],
      );
      final app = await openWith(tester, repository);
      await confirm(tester, '482913');

      final call = repository.verifies.single;
      expect(call.code, '482913');
      expect(call.phone, '+962791234567');
      expect(call.purpose, OtpPurpose.register);
      expect(call.draft, _draft);
      final session = app.container.read(sessionProvider);
      expect(session, isA<SessionSignedIn>());
      expect(session.user, _user);
      expect(app.container.read(registrationDraftProvider), isNull);
      expect(app.container.read(otpChallengeProvider), isNull);
      expect(app.location, '/esims');
      expect(find.byType(VerifyOtpPage), findsNothing);
    });

    testWidgets('the mock API flow signs in and returns to from', (
      tester,
    ) async {
      final app = await reachVerify(tester);
      await confirm(tester, '482913');
      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      expect(app.container.read(sessionProvider).user!.name, 'Omar Ali');
      expect(app.location, '/esims');
    });

    testWidgets('without the form in memory it goes back to 10.1', (
      tester,
    ) async {
      final repository = _VerifyFake();
      useGoldenPhone(tester);
      final app = await pumpTestApp(
        tester,
        overrides: [
          ...noOrdersOverrides,
          authRepositoryProvider.overrideWithValue(repository),
        ],
      );
      // As after an app restart: a deep link to 10.1.2, nothing in memory.
      await app.go('/auth/verify?purpose=register&from=%2Fesims');
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(app.location, '/auth/register?from=%2Fesims');
      expect(find.text('عبّي بياناتك مرة ثانية لو سمحت'), findsOneWidget);
      expect(repository.verifies, isEmpty);
    });

    testWidgets('email_taken goes back to 10.1 with the error, still filled', (
      tester,
    ) async {
      // Taken between 10.1 and 10.1.2, so only verify refuses it.
      final app = await openWith(
        tester,
        _VerifyFake(verify: [_error(AuthErrorCode.emailTaken, status: 409)]),
      );
      await confirm(tester, '482913');
      expect(find.byType(VerifyOtpPage), findsNothing);
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(
        app.container
            .read(registerControllerProvider)
            .errorFor(RegisterField.email),
        const RegisterFieldError.taken(),
      );
      // The form is refilled from the kept draft.
      expect(find.text('omar@example.com'), findsOneWidget);
      expect(find.text('Omar Ali'), findsOneWidget);
      expect(find.text('79 123 4567'), findsOneWidget);
      expect(app.container.read(registrationDraftProvider), isNotNull);
      expect(app.container.read(sessionProvider).isSignedIn, isFalse);
    });

    for (final (code, field) in [
      (AuthErrorCode.phoneTaken, RegisterField.phone),
      (ApiErrorCode.validationFailed, RegisterField.name),
    ]) {
      testWidgets('$code goes back to 10.1 with the field error', (
        tester,
      ) async {
        final error = code == ApiErrorCode.validationFailed
            ? const ApiException(
                errorCode: ApiErrorCode.validationFailed,
                statusCode: 422,
                errors: {
                  'name': ['الاسم قصير.'],
                },
              )
            : _error(code, status: 409);
        final app = await openWith(tester, _VerifyFake(verify: [error]));
        await confirm(tester, '482913');
        expect(find.byType(VerifyOtpPage), findsNothing);
        expect(find.byType(RegisterPage), findsOneWidget);
        expect(
          app.container.read(registerControllerProvider).errorFor(field),
          isNotNull,
        );
      });
    }

    testWidgets('Edit on 10.1.2 goes back and focuses the phone field', (
      tester,
    ) async {
      await reachVerify(tester);
      await tester.tap(find.byKey(const ValueKey('verifyPhonePill')));
      await tester.pumpAndSettle();
      expect(find.byType(VerifyOtpPage), findsNothing);
      final phone = tester.widget<TextField>(find.byType(TextField).at(2));
      expect(phone.focusNode!.hasFocus, isTrue);
      expect(
        phone.controller!.selection,
        const TextSelection(baseOffset: 0, extentOffset: 11),
      );
    });
  });

  group('reset', () {
    testWidgets('goes to 10.3 with the reset token', (tester) async {
      final repository = _VerifyFake(
        verify: [
          const OtpVerifiedReset(ResetToken(token: 'rt-1', expiresIn: 900)),
        ],
      );
      final app = await openWith(
        tester,
        repository,
        purpose: OtpPurpose.reset,
        withDraft: false,
      );
      await confirm(tester, '482913');
      expect(repository.verifies.single.purpose, OtpPurpose.reset);
      expect(repository.verifies.single.draft, isNull);
      expect(
        app.container.read(passwordResetProvider),
        const PasswordReset(
          phone: '+962791234567',
          token: ResetToken(token: 'rt-1', expiresIn: 900),
        ),
      );
      expect(app.container.read(otpChallengeProvider), isNull);
      expect(_top(app), '/auth/reset-password?from=%2Fesims');
      expect(find.byType(VerifyOtpPage), findsNothing);
      expect(app.container.read(sessionProvider).isSignedIn, isFalse);
    });

    testWidgets('without a code in memory it goes back to 10.2', (
      tester,
    ) async {
      useGoldenPhone(tester);
      final app = await pumpTestApp(tester, overrides: noOrdersOverrides);
      await app.go('/auth/verify?purpose=reset');
      expect(app.location, '/auth/forgot');
    });
  });

  group('code errors', () {
    testWidgets('otp_invalid shows the attempts left and clears the boxes', (
      tester,
    ) async {
      final repository = _VerifyFake(
        verify: [
          _error(AuthErrorCode.otpInvalid, data: {'attempts_remaining': 3}),
        ],
      );
      await openWith(tester, repository);
      await confirm(tester, '000000');
      expect(find.text('الرمز غلط، ضايلك 3 محاولات'), findsOneWidget);
      expect(tester.widget<TextField>(_code).controller!.text, isEmpty);
      expect(find.byType(VerifyOtpPage), findsOneWidget);

      // Typing again clears the message.
      await tester.enterText(_code, '1');
      await tester.pump();
      expect(find.text('الرمز غلط، ضايلك 3 محاولات'), findsNothing);
    });

    testWidgets('otp_invalid without a count asks to try again', (
      tester,
    ) async {
      await openWith(
        tester,
        _VerifyFake(verify: [_error(AuthErrorCode.otpInvalid)]),
      );
      await confirm(tester, '000000');
      expect(find.text('الرمز غلط، جرّب مرة ثانية'), findsOneWidget);
    });

    testWidgets('otp_expired offers a resend, and a new code unlocks it', (
      tester,
    ) async {
      final repository = _VerifyFake(
        verify: [_error(AuthErrorCode.otpExpired)],
        send: [_sent(OtpChannel.whatsapp)],
      );
      final app = await openWith(tester, repository, cooldown: 0);
      final before = app.container.read(otpChallengeProvider)!;
      await confirm(tester, '111111');
      expect(find.text('خلص وقت الرمز. اطلب رمز جديد'), findsOneWidget);
      await tester.enterText(_code, '123456');
      await tester.pump();
      expect(_button(tester).onPressed, isNull, reason: 'needs a new code');

      await tester.tap(find.text('أرسل مرة ثانية'));
      await tester.pumpAndSettle();
      expect(repository.sends, [OtpChannel.whatsapp]);
      expect(find.text('خلص وقت الرمز. اطلب رمز جديد'), findsNothing);
      expect(find.text('بعتنالك رمز جديد'), findsOneWidget);
      expect(app.container.read(otpChallengeProvider), isNot(before));
      // The countdown starts again from the new cooldown.
      expect(find.textContaining('إعادة الإرسال بعد'), findsOneWidget);
      await tester.enterText(_code, '123456');
      await tester.pump();
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('otp_max_attempts requires a new code', (tester) async {
      await openWith(
        tester,
        _VerifyFake(
          verify: [_error(AuthErrorCode.otpMaxAttempts, status: 429)],
        ),
      );
      await confirm(tester, '222222');
      expect(find.text('غلطت بالرمز كثير. اطلب رمز جديد'), findsOneWidget);
      await tester.enterText(_code, '123456');
      await tester.pump();
      expect(find.text('غلطت بالرمز كثير. اطلب رمز جديد'), findsOneWidget);
      expect(_button(tester).onPressed, isNull);
    });

    testWidgets('otp_not_found goes back to the start', (tester) async {
      final app = await openWith(
        tester,
        _VerifyFake(verify: [_error(AuthErrorCode.otpNotFound, status: 404)]),
      );
      await confirm(tester, '333333');
      expect(find.byType(VerifyOtpPage), findsNothing);
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(
        find.text('ما في رمز فعّال لهالرقم. اطلب رمز جديد'),
        findsOneWidget,
      );
      expect(app.container.read(otpChallengeProvider), isNull);
    });

    testWidgets('a 422 on the code shows under the boxes', (tester) async {
      await openWith(
        tester,
        _VerifyFake(
          verify: [
            const ApiException(
              errorCode: ApiErrorCode.validationFailed,
              statusCode: 422,
              errors: {
                'code': ['الرمز لازم يكون 6 أرقام.'],
              },
            ),
          ],
        ),
      );
      await confirm(tester, '482913');
      expect(find.text('الرمز لازم يكون 6 أرقام.'), findsOneWidget);
      expect(find.byType(VerifyOtpPage), findsOneWidget);
    });

    testWidgets('a server error shows a notice and stays', (tester) async {
      await openWith(
        tester,
        _VerifyFake(verify: [_error('server_error', status: 500)]),
      );
      await confirm(tester, '482913');
      expect(find.text('server says server_error'), findsOneWidget);
      expect(find.byType(VerifyOtpPage), findsOneWidget);
    });

    testWidgets('a double tap verifies once', (tester) async {
      final repository = _VerifyFake(
        verify: [_error(AuthErrorCode.otpInvalid)],
      );
      await openWith(tester, repository);
      await tester.enterText(_code, '482913');
      await tester.pump();
      await tester.tap(_confirm);
      await tester.tap(_confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repository.verifies, hasLength(1));
    });
  });

  group('resend', () {
    testWidgets('"Send by SMS instead" resends by SMS', (tester) async {
      final repository = _VerifyFake(send: [_sent(OtpChannel.sms)]);
      final app = await openWith(tester, repository, cooldown: 0);
      await tester.tap(find.text('أرسل عبر SMS بدل واتساب'));
      await tester.pumpAndSettle();
      expect(repository.sends, [OtpChannel.sms]);
      final challenge = app.container.read(otpChallengeProvider)!;
      expect(challenge.channel, OtpChannel.sms);
      expect(challenge.requestedChannel, OtpChannel.sms);
      expect(find.text('بعتنالك رمز من 6 أرقام برسالة SMS'), findsOneWidget);
      expect(find.text('أرسل عبر SMS بدل واتساب'), findsNothing);
    });

    testWidgets('a limited resend shows the countdown notice', (tester) async {
      await openWith(
        tester,
        _VerifyFake(
          send: [
            _error(
              AuthErrorCode.otpCooldown,
              status: 429,
              data: {'resend_cooldown': 30},
            ),
          ],
        ),
        cooldown: 0,
      );
      await tester.tap(find.text('أرسل مرة ثانية'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('استنى شوي، بتقدر تطلب رمز جديد بعد 30 ثانية'),
        findsOneWidget,
      );
    });

    testWidgets('a failed resend shows the error', (tester) async {
      await openWith(
        tester,
        _VerifyFake(send: [_error(AuthErrorCode.otpSendFailed, status: 503)]),
        cooldown: 0,
      );
      await tester.tap(find.text('أرسل مرة ثانية'));
      await tester.pumpAndSettle();
      expect(find.text('ما قدرنا نبعتلك الرمز، جرّب كمان مرة'), findsOneWidget);
    });
  });

  testWidgets('works in English, the phone LTR', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    await openWith(tester, _VerifyFake());
    expect(find.text('Enter the verification code'), findsOneWidget);
    expect(
      find.text('We sent a 6-digit code to your WhatsApp'),
      findsOneWidget,
    );
    final number = tester.widget<Text>(find.text('+962 79 123 4567'));
    expect(number.textDirection, TextDirection.ltr);
    expect(find.widgetWithText(AppButton, 'Confirm'), findsOneWidget);
  });
}
