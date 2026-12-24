// Golden images of Verify OTP (10.1.2) in Arabic and English at 390×844:
// the code just sent by WhatsApp (countdown 00:45, as in the frame), and a
// wrong code (`otp_invalid`). Compared with the Stitch frame `16965290`
// "رمز التحقق".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_controller.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

class _WrongCode extends FakeAuthRepository {
  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) async => throw const ApiException(
    errorCode: AuthErrorCode.otpInvalid,
    statusCode: 422,
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      overrides: [authRepositoryProvider.overrideWithValue(_WrongCode())],
    );
    final c = app.container;
    final keep = c.listen(registrationDraftProvider, (_, _) {});
    addTearDown(keep.close);
    c
        .read(registrationDraftProvider.notifier)
        .set(
          const SignUpDraft(
            draft: RegistrationDraft(
              name: 'Omar Ali',
              email: 'omar@example.com',
              phone: '+962791234567',
              password: 'secret123',
              acceptTerms: true,
            ),
            check: RegisterCheck(
              phone: '+962791234567',
              whatsappAvailable: true,
            ),
          ),
        );
    c
        .read(otpChallengeProvider.notifier)
        .set(
          OtpChallenge(
            purpose: OtpPurpose.register,
            phone: '+962791234567',
            requestedChannel: OtpChannel.whatsapp,
            result: const OtpSendResult(
              phone: '+962791234567',
              channel: OtpChannel.whatsapp,
              expiresIn: 300,
              resendCooldown: 45,
              sendsRemaining: 3,
            ),
            sentAt: c.read(otpClockProvider)(),
          ),
        );
    await app.go('/auth/register?from=%2Fesims');
    app.router.push('/auth/verify?purpose=register&from=%2Fesims');
    await tester.pumpAndSettle();
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.1.2 verify OTP, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(VerifyOtpPage),
        matchesGoldenFile(goldenFile('10.1.2_verify_otp', locale)),
      );
    });

    testWidgets('10.1.2 verify OTP, wrong code, $lang', (tester) async {
      await open(tester, locale);
      await tester.enterText(find.byKey(const ValueKey('otpField')), '000000');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // The button's ripple fades out.
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(
        find.byType(VerifyOtpPage),
        matchesGoldenFile(goldenFile('10.1.2_verify_otp_invalid', locale)),
      );
    });
  }
}
