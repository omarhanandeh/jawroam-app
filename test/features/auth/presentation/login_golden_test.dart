// Golden images of Login (10) in Arabic and English at 390×844: the default
// state, and after a wrong password (the inline error). Compared with the
// Stitch frame `ba2b64c6` "تسجيل الدخول - الحالة الافتراضية".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester);
    await app.go('/auth/login?from=%2Fesims');
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10 login, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(LoginPage),
        matchesGoldenFile(goldenFile('10_login', locale)),
      );
    });

    testWidgets('10 login, wrong password, $lang', (tester) async {
      await open(tester, locale);
      await tester.enterText(find.byType(TextField).at(0), '0791234567');
      await tester.enterText(find.byType(TextField).at(1), 'wrong-pass');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LoginPage),
        matchesGoldenFile(goldenFile('10_login_invalid', locale)),
      );
    });
  }
}
