// Golden images of Sign up (10.1) in Arabic and English at 390×844: the
// empty form, the form after a tap on the button with nothing filled in,
// and a filled form after `phone_taken`. Compared with the
// Stitch frame `ccdebacb` "أنشئ حسابك".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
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
    await app.go('/auth/register?from=%2Fesims');
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.1 sign up, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(RegisterPage),
        matchesGoldenFile(goldenFile('10.1_register', locale)),
      );
    });

    testWidgets('10.1 sign up, tapped with nothing filled in, $lang', (
      tester,
    ) async {
      await open(tester, locale);
      await tester.ensureVisible(find.byType(AppButton));
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      // The bottom of the form: the last fields, the red terms box and the
      // button, still enabled.
      await tester.ensureVisible(find.byType(AppButton));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(RegisterPage),
        matchesGoldenFile(goldenFile('10.1_register_missing', locale)),
      );
    });

    testWidgets('10.1 sign up, phone taken, $lang', (tester) async {
      await open(tester, locale);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Omar Ali');
      await tester.enterText(fields.at(1), 'omar@example.com');
      await tester.enterText(fields.at(2), '790000000');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.ensureVisible(find.byType(AppButton));
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField).at(2));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(RegisterPage),
        matchesGoldenFile(goldenFile('10.1_register_phone_taken', locale)),
      );
    });
  }
}
