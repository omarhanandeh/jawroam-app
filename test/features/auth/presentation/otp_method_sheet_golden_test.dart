// Golden images of the OTP method sheet over Sign up, in Arabic and English
// at 390×844: 10.1.1 (WhatsApp recommended and selected) and 10.1.1b (the
// rate-limited banner, CTA disabled). Compared with the Stitch frames
// `e5cd5274` and `e0609c0e`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  /// Five minutes before `blocked_until` in `errors/otp_blocked.json`.
  final clock = DateTime.utc(2026, 12, 14, 10, 25);

  Future<void> openSheet(
    WidgetTester tester,
    Locale locale,
    String phone,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      overrides: [otpClockProvider.overrideWithValue(() => clock)],
    );
    await app.go('/auth/register?from=%2Fesims');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Omar Ali');
    await tester.enterText(fields.at(1), 'omar@example.com');
    await tester.enterText(fields.at(2), phone);
    await tester.enterText(fields.at(3), 'secret123');
    await tester.enterText(fields.at(4), 'secret123');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    final submit = find.byType(AppButton).first;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10.1.1 OTP method sheet, $lang', (tester) async {
      await openSheet(tester, locale, '0791234567');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('10.1.1_otp_method_sheet', locale)),
      );
    });

    testWidgets('10.1.1b OTP method sheet, rate limited, $lang', (
      tester,
    ) async {
      await openSheet(tester, locale, '790000002');
      await tester.tap(find.byType(AppButton).last);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('10.1.1b_otp_rate_limited', locale)),
      );
    });
  }
}
