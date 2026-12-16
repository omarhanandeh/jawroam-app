import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/match_hint.dart';
import 'package:jawroam_app/core/widgets/password_field.dart';
import 'package:jawroam_app/core/widgets/password_strength_meter.dart';
import 'package:jawroam_app/core/widgets/phone_field.dart';
import 'package:jawroam_app/core/widgets/rule_chip.dart';

import '../../helpers/widget_test_app.dart';

Widget _wrap(Widget child) =>
    Padding(padding: const EdgeInsets.all(16), child: child);

TextField _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

/// The colours of the 4 meter bars.
List<Color?> _bars(WidgetTester tester) => [
  for (var i = 0; i < 4; i++)
    (tester
                .widget<AnimatedContainer>(
                  find.byKey(ValueKey('passwordStrengthBar$i')),
                )
                .decoration!
            as BoxDecoration)
        .color,
];

void main() {
  group('PhoneField', () {
    testWidgets('+962 block on the left in Arabic, then the LTR input', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const PhoneField(label: 'رقم الهاتف')),
      );
      expect(find.text('+962'), findsOneWidget);
      expect(find.text('🇯🇴'), findsOneWidget);
      expect(find.text('7X XXX XXXX'), findsOneWidget);
      expect(
        tester.getCenter(find.text('+962')).dx,
        lessThan(tester.getCenter(find.byType(EditableText)).dx),
        reason: 'the box is LTR in RTL too',
      );
      // The label keeps the app's direction (right-aligned in Arabic).
      expect(
        tester.getTopRight(find.text('رقم الهاتف')).dx,
        greaterThan(tester.getTopRight(find.byType(TextField)).dx - 40),
      );
      final field = _field(tester);
      expect(field.textDirection, TextDirection.ltr);
      expect(field.keyboardType, TextInputType.phone);
      expect(tester.getSize(find.byType(TextField)).height, 48);
    });

    testWidgets('typing 07… formats the number and reports E.164', (
      tester,
    ) async {
      final values = <String?>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(PhoneField(controller: controller, onChanged: values.add)),
      );
      await tester.enterText(find.byType(TextField), '0791234567');
      expect(controller.text, '79 123 4567');
      expect(values.last, '+962791234567');
      expect(PhoneField.e164Of(controller), '+962791234567');

      await tester.enterText(find.byType(TextField), '79123');
      expect(controller.text, '79 123');
      expect(values.last, isNull, reason: 'not complete yet');
    });

    testWidgets('a pasted +962 number is accepted', (tester) async {
      String? e164;
      await pumpWidgetInApp(
        tester,
        child: _wrap(PhoneField(onChanged: (v) => e164 = v)),
      );
      await tester.enterText(find.byType(TextField), '+962 79 123 4567');
      expect(find.text('79 123 4567'), findsOneWidget);
      expect(e164, '+962791234567');
    });

    testWidgets('read-only: shows the value, verified chip, muted block', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          const PhoneField(
            label: 'رقم الهاتف',
            value: '+962791234567',
            readOnly: true,
            verified: true,
          ),
        ),
      );
      expect(find.text('79 123 4567'), findsOneWidget);
      expect(find.text('موثّق'), findsOneWidget);
      expect(_field(tester).readOnly, isTrue);
      final block = tester.widget<Container>(
        find
            .ancestor(of: find.text('+962'), matching: find.byType(Container))
            .first,
      );
      expect((block.decoration! as BoxDecoration).color, AppPalette.surfaceLow);
      await tester.enterText(find.byType(TextField), '780000000');
      expect(find.text('79 123 4567'), findsOneWidget);
    });

    testWidgets('verified chip in English; API error on phone', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: _wrap(
          const PhoneField(
            label: 'Phone',
            value: '0791234567',
            readOnly: true,
            verified: true,
            errorText: 'Taken',
          ),
        ),
      );
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Taken'), findsOneWidget);
    });

    testWidgets('filled variant', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const PhoneField(variant: AppTextFieldVariant.filled)),
      );
      expect(_field(tester).decoration!.fillColor, AppPalette.surfaceLow);
    });
  });

  group('PasswordField', () {
    testWidgets('obscured with a toggle, the hint and autofill', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          const PasswordField(label: 'كلمة المرور', newPassword: true),
        ),
      );
      expect(find.text('8 أحرف على الأقل'), findsOneWidget);
      expect(_field(tester).obscureText, isTrue);
      expect(_field(tester).autofillHints, [AutofillHints.newPassword]);
      await tester.tap(find.byTooltip('إظهار كلمة المرور'));
      await tester.pump();
      expect(_field(tester).obscureText, isFalse);
    });

    testWidgets('current password autofill', (tester) async {
      await pumpWidgetInApp(tester, child: _wrap(const PasswordField()));
      expect(_field(tester).autofillHints, [AutofillHints.password]);
    });
  });

  group('PasswordRules', () {
    test('the rule: 8 characters including a number', () {
      expect(PasswordRules.isValid('abcdefg1'), isTrue);
      expect(PasswordRules.isValid('abcdefgh'), isFalse);
      expect(PasswordRules.isValid('abc1'), isFalse);
      expect(PasswordRules.isValid('كلمةسر١٢'), isTrue, reason: 'Arabic digit');
    });

    test('the meter has 4 levels', () {
      expect(PasswordStrength.values, hasLength(4));
      expect(PasswordRules.strength(''), PasswordStrength.none);
      expect(PasswordRules.strength('abc'), PasswordStrength.weak);
      expect(PasswordRules.strength('abcdefgh'), PasswordStrength.weak);
      expect(PasswordRules.strength('abcdefg1'), PasswordStrength.medium);
      expect(PasswordRules.strength('Abcdefg1'), PasswordStrength.strong);
      expect(PasswordRules.strength('Pass@2024Jaw'), PasswordStrength.strong);
    });

    test('a password that breaks the rule is never strong', () {
      // Length, mixed case and a symbol: 3 points, but no number.
      expect(PasswordRules.score('Abcdefg!'), 3);
      expect(PasswordRules.strength('Abcdefg!'), PasswordStrength.medium);
    });

    test('score counts each point', () {
      expect(PasswordRules.score(''), 0);
      expect(PasswordRules.score('abcdefgh'), 1);
      expect(PasswordRules.score('abcdefg1'), 2);
      expect(PasswordRules.score('Abcdefg1'), 3);
      expect(PasswordRules.score('Abcdef1!'), 4);
    });
  });

  group('PasswordStrengthMeter', () {
    Future<void> pump(WidgetTester tester, String password, {Locale? locale}) =>
        pumpWidgetInApp(
          tester,
          locale: locale ?? const Locale('ar'),
          child: _wrap(PasswordStrengthMeter(password: password)),
        );

    testWidgets('empty: 4 empty bars and no label', (tester) async {
      await pump(tester, '');
      expect(_bars(tester), List.filled(4, AppPalette.surfaceHigh));
      expect(find.text('ضعيفة'), findsNothing);
    });

    testWidgets('weak: 1 red bar', (tester) async {
      await pump(tester, 'abc');
      expect(_bars(tester), [
        AppPalette.error,
        AppPalette.surfaceHigh,
        AppPalette.surfaceHigh,
        AppPalette.surfaceHigh,
      ]);
      expect(find.text('ضعيفة'), findsOneWidget);
    });

    testWidgets('medium: 2 amber bars', (tester) async {
      await pump(tester, 'abcdefg1');
      expect(_bars(tester).where((c) => c == AppPalette.warning), hasLength(2));
      expect(find.text('متوسطة'), findsOneWidget);
    });

    testWidgets('strong: teal bars, one per point', (tester) async {
      await pump(tester, 'Abcdefg1', locale: const Locale('en'));
      expect(_bars(tester), [
        AppPalette.secondary,
        AppPalette.secondary,
        AppPalette.secondary,
        AppPalette.surfaceHigh,
      ]);
      expect(find.text('Strong'), findsOneWidget);
      await pump(tester, 'Abcdef1!', locale: const Locale('en'));
      expect(_bars(tester), List.filled(4, AppPalette.secondary));
    });
  });

  group('MatchHint', () {
    testWidgets('nothing until the confirmation is typed', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const MatchHint(password: 'abc', confirmation: ''),
      );
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('match and mismatch', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const MatchHint(password: 'abcdefg1', confirmation: 'abcdefg1'),
      );
      expect(find.text('كلمتين المرور متطابقات'), findsOneWidget);
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: const MatchHint(password: 'abcdefg1', confirmation: 'abcdefg2'),
      );
      expect(find.text('Passwords don’t match'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Passwords don’t match')).style?.color,
        AppPalette.error,
      );
      expect(MatchHint.matches('a', 'a'), isTrue);
      expect(MatchHint.matches('', ''), isFalse);
    });
  });

  group('RuleChip', () {
    testWidgets('met and unmet colours', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RuleChip(label: 'met', met: true),
            RuleChip(label: 'unmet', met: false),
          ],
        ),
      );
      Color? background(String label) =>
          (tester
                      .widget<AnimatedContainer>(
                        find.ancestor(
                          of: find.text(label),
                          matching: find.byType(AnimatedContainer),
                        ),
                      )
                      .decoration!
                  as BoxDecoration)
              .color;
      expect(background('met'), AppPalette.successSurface);
      expect(background('unmet'), AppPalette.surfaceContainer);
      expect(
        tester.widget<Text>(find.text('met')).style?.color,
        AppPalette.secondary,
      );
    });

    testWidgets('PasswordRulesBox follows the rule', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const PasswordRulesBox(password: 'abcdefg1')),
      );
      expect(find.text('شروط كلمة المرور:'), findsOneWidget);
      expect(tester.widget<RuleChip>(find.byType(RuleChip)).met, isTrue);
    });
  });
}
