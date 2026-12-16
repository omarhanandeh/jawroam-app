// Golden images of New password (10.3) in Arabic and English at 390×844:
// empty, and filled with a strong password that matches (as in the frame).
// Compared with the Stitch frame `0103ed0e` "تعيين كلمة المرور الجديدة".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/presentation/reset_password_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _config);
    await app.go('/auth/forgot?from=%2Fesims');
    app.container
        .read(passwordResetProvider.notifier)
        .set(
          const PasswordReset(
            phone: '+962791234567',
            token: ResetToken(token: 'rt-1', expiresIn: 900),
          ),
        );
    app.router.push('/auth/reset-password?from=%2Fesims');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.3 new password, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(ResetPasswordPage),
        matchesGoldenFile(goldenFile('10.3_reset_password', locale)),
      );
    });

    testWidgets('10.3 new password, strong and matching, $lang', (
      tester,
    ) async {
      await open(tester, locale);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Pass@2024Jaw');
      await tester.enterText(fields.at(1), 'Pass@2024Jaw');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ResetPasswordPage),
        matchesGoldenFile(goldenFile('10.3_reset_password_filled', locale)),
      );
    });
  }
}
