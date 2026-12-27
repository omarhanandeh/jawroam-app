// Golden images of Forgot password (10.2) in Arabic and English at 390×844:
// empty, as in the frame, with a number typed, and for a number with no
// account (the notice with "Create account").
// Compared with the Stitch frame `d21dd276` "نسيت كلمة السر".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// The server's `account_not_found` (its own texts: the mock's are Arabic
/// only).
class _NoAccount extends FakeAuthRepository {
  _NoAccount(this.locale);

  final Locale locale;

  ApiException get _error => ApiException(
    errorCode: AuthErrorCode.accountNotFound,
    statusCode: 404,
    message: locale.languageCode == 'ar'
        ? 'ما لقينا حساب بهالرقم. تأكد من الرقم أو اعمل حساب جديد.'
        : 'We couldn’t find an account with this number. Check the number '
              'or create an account.',
  );

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) async => throw _error;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(
    WidgetTester tester,
    Locale locale, {
    AuthRepository? repository,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: _config,
      overrides: [
        if (repository != null)
          authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await app.go('/auth/login?from=%2Fesims');
    app.router.push('/auth/forgot?from=%2Fesims');
    await tester.pumpAndSettle();
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.2 forgot password, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(ForgotPasswordPage),
        matchesGoldenFile(goldenFile('10.2_forgot_password', locale)),
      );
    });

    testWidgets('10.2 forgot password, number typed, $lang', (tester) async {
      await open(tester, locale);
      await tester.enterText(find.byType(TextField), '0791234567');
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ForgotPasswordPage),
        matchesGoldenFile(goldenFile('10.2_forgot_password_filled', locale)),
      );
    });

    testWidgets('10.2 forgot password, no account, $lang', (tester) async {
      await open(tester, locale, repository: _NoAccount(locale));
      await tester.enterText(find.byType(TextField), '0791234567');
      await tester.pump();
      await tester.tap(find.byType(AppButton).first);
      await tester.pumpAndSettle();
      // The sheet's "Send code".
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ForgotPasswordPage),
        matchesGoldenFile(
          goldenFile('10.2_forgot_password_no_account', locale),
        ),
      );
    });
  }
}
