import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/otp_input.dart';
import 'package:jawroam_app/core/widgets/resend_timer.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

Widget _wrap(Widget child) =>
    Padding(padding: const EdgeInsets.all(24), child: child);

Finder get _field => find.byKey(const ValueKey('otpField'));
Finder _box(int i) => find.byKey(ValueKey('otpBox$i'));

String _digit(WidgetTester tester, int i) => tester
    .widget<Text>(find.descendant(of: _box(i), matching: find.byType(Text)))
    .data!;

Color _border(WidgetTester tester, int i) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: _box(i), matching: find.byType(AnimatedContainer)),
  );
  return ((box.decoration! as BoxDecoration).border! as Border).top.color;
}

String _boxes(WidgetTester tester) =>
    [for (var i = 0; i < 6; i++) _digit(tester, i)].join();

void main() {
  group('OtpInput', () {
    testWidgets('6 boxes, 56 high, left to right in Arabic too', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: _wrap(const OtpInput()));
      for (var i = 0; i < 6; i++) {
        expect(_box(i), findsOneWidget);
        expect(tester.getSize(_box(i)).height, 56);
        expect(tester.getSize(_box(i)).width, lessThanOrEqualTo(48));
      }
      expect(
        tester.getCenter(_box(0)).dx,
        lessThan(tester.getCenter(_box(5)).dx),
        reason: 'LTR in RTL',
      );
      final field = tester.widget<TextField>(_field);
      expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
      expect(field.keyboardType, TextInputType.number);
      expect(field.textDirection, TextDirection.ltr);
    });

    testWidgets('typing fills the next box and moves the focus ring', (
      tester,
    ) async {
      final changes = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(OtpInput(onChanged: changes.add)),
      );
      await tester.tapAt(tester.getCenter(_box(3)));
      await tester.pump();
      expect(_border(tester, 0), AppPalette.cyanLight, reason: 'first empty');

      await tester.enterText(_field, '4');
      await tester.pump();
      expect(_boxes(tester), '4');
      expect(_border(tester, 1), AppPalette.cyanLight);
      expect(_border(tester, 0), isNot(AppPalette.cyanLight));

      await tester.enterText(_field, '48');
      await tester.pump();
      expect(_digit(tester, 1), '8');
      expect(_border(tester, 2), AppPalette.cyanLight);
      expect(changes, ['4', '48']);
    });

    testWidgets('backspace empties the last box and goes back', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(OtpInput(controller: controller)),
      );
      await tester.enterText(_field, '482');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(controller.text, '48');
      expect(_digit(tester, 2), '');
      expect(_border(tester, 2), AppPalette.cyanLight);
    });

    testWidgets('paste: a code inside text, Arabic digits, extra digits', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(OtpInput(controller: controller)),
      );
      await tester.enterText(_field, 'رمز جوروم: 482913 (+962)');
      await tester.pump();
      expect(controller.text, '482913');
      expect(_boxes(tester), '482913');

      await tester.enterText(_field, '٤٨٢٩١٣');
      expect(controller.text, '482913');

      await tester.enterText(_field, '12345678');
      expect(controller.text, '123456');

      // A paste replaces a partly typed code.
      await tester.enterText(_field, '12');
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '12 Code: 765432'),
      );
      await tester.pump();
      expect(controller.text, '765432');
    });

    testWidgets('a 7th digit is ignored', (tester) async {
      final controller = TextEditingController(text: '482913');
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(OtpInput(controller: controller)),
      );
      await tester.enterText(_field, '4829137');
      expect(controller.text, '482913');
    });

    testWidgets('onCompleted fires each time the code becomes complete', (
      tester,
    ) async {
      final done = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(OtpInput(onCompleted: done.add)),
      );
      await tester.enterText(_field, '48291');
      expect(done, isEmpty);
      await tester.enterText(_field, '482913');
      expect(done, ['482913']);
      await tester.enterText(_field, '4829137');
      expect(done, ['482913'], reason: 'unchanged code');
      await tester.enterText(_field, '48291');
      await tester.enterText(_field, '482910');
      expect(done, ['482913', '482910']);
    });

    testWidgets('error state: red boxes and the message', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const OtpInput(errorText: 'الرمز غلط، جرّب مرة ثانية')),
      );
      expect(find.text('الرمز غلط، جرّب مرة ثانية'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(_border(tester, i), AppPalette.error);
      }
    });

    testWidgets('screen readers hear one labelled field', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpWidgetInApp(tester, child: _wrap(const OtpInput()));
      expect(find.bySemanticsLabel('رمز التحقق'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('ResendTimer', () {
    test('format', () {
      expect(ResendTimer.format(45), '00:45');
      expect(ResendTimer.format(60), '01:00');
      expect(ResendTimer.format(90), '01:30');
      expect(ResendTimer.format(0), '00:00');
      expect(ResendTimer.format(-3), '00:00');
    });

    String countdown(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const ValueKey('resendCountdown')))
        .textSpan!
        .toPlainText();

    testWidgets('counts down from the server value, then shows the links', (
      tester,
    ) async {
      var finished = 0;
      var resent = 0;
      var sms = 0;
      await pumpWidgetInApp(
        tester,
        child: ResendTimer(
          seconds: 45,
          onResend: () => resent++,
          onSendSms: () => sms++,
          onFinished: () => finished++,
        ),
      );
      expect(countdown(tester), contains('إعادة الإرسال بعد'));
      expect(countdown(tester), contains('00:45'));
      expect(find.text('أرسل مرة ثانية'), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      expect(countdown(tester), contains('00:44'));

      await tester.pump(const Duration(seconds: 44));
      expect(find.byKey(const ValueKey('resendCountdown')), findsNothing);
      expect(finished, 1);
      await tester.tap(find.text('أرسل مرة ثانية'));
      await tester.tap(find.text('أرسل عبر SMS بدل واتساب'));
      expect((resent, sms), (1, 1));
    });

    testWidgets('no SMS link without onSendSms; busy disables the links', (
      tester,
    ) async {
      var resent = 0;
      Widget timer({required bool busy}) =>
          ResendTimer(seconds: 0, busy: busy, onResend: () => resent++);
      await pumpWidgetInApp(tester, child: timer(busy: true));
      expect(find.text('أرسل عبر SMS بدل واتساب'), findsNothing);
      await tester.tap(find.text('أرسل مرة ثانية'));
      expect(resent, 0);

      await pumpWidgetInApp(tester, child: timer(busy: false));
      await tester.tap(find.text('أرسل مرة ثانية'));
      expect(resent, 1);
    });

    testWidgets('counts from sentAt, and restarts with a new cooldown', (
      tester,
    ) async {
      final sentAt = clock.now().subtract(const Duration(seconds: 20));
      await pumpWidgetInApp(
        tester,
        child: ResendTimer(seconds: 60, sentAt: sentAt, onResend: () {}),
      );
      expect(countdown(tester), contains('00:40'));

      await pumpWidgetInApp(
        tester,
        child: ResendTimer(seconds: 90, sentAt: clock.now(), onResend: () {}),
      );
      expect(countdown(tester), contains('01:30'));
    });

    testWidgets('English, and a screen-reader label with the seconds', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: ResendTimer(seconds: 3, onResend: () {}),
      );
      expect(countdown(tester), contains('Resend in'));
      expect(find.bySemanticsLabel('You can resend in 3 seconds'), findsOne);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Send again'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('otp input and resend timer, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 420) * goldenPixelRatio;
        final typing = TextEditingController(text: '48');
        final wrong = TextEditingController(text: '482913');
        final focus = FocusNode();
        addTearDown(typing.dispose);
        addTearDown(wrong.dispose);
        addTearDown(focus.dispose);
        final ar = locale.languageCode == 'ar';
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                // The 10.1.2 card's inner width: 390 − 2 × 16 − 2 × 24.
                padding: const EdgeInsets.symmetric(
                  horizontal: 40,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    const OtpInput(),
                    const SizedBox(height: 24),
                    OtpInput(controller: typing, focusNode: focus),
                    const SizedBox(height: 24),
                    OtpInput(
                      controller: wrong,
                      errorText: ar
                          ? 'الرمز غلط، جرّب مرة ثانية'
                          : 'Wrong code, try again',
                    ),
                    const SizedBox(height: 24),
                    ResendTimer(seconds: 45, onResend: () {}),
                    const SizedBox(height: 8),
                    ResendTimer(seconds: 0, onResend: () {}, onSendSms: () {}),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        focus.requestFocus();
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/otp_resend_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
