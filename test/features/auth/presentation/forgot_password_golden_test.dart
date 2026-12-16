// Golden images of Forgot password (10.2) in Arabic and English at 390×844:
// empty, as in the frame, and with a number typed (Continue enabled).
// Compared with the Stitch frame `d21dd276` "نسيت كلمة المرور".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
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
  }
}
