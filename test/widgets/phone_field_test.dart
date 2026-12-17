// T-R.2: PhoneField as the auth pages use it, one keystroke at a time.
//
// Layout, the read-only state and paste are in test/core/widgets/
// phone_password_fields_test.dart; these tests type and delete the way a
// person does, through the text input connection, so the formatter sees
// every single edit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/phone_field.dart';

import '../helpers/widget_test_app.dart';

Finder get _input => find.byType(TextField);

TextEditingValue _value(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).textEditingValue;

String _text(WidgetTester tester) => _value(tester).text;

int _cursor(WidgetTester tester) => _value(tester).selection.baseOffset;

/// Types [keys] one at a time at the cursor.
Future<void> _type(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    final text = _text(tester);
    final at = _cursor(tester);
    final next = text.substring(0, at) + key + text.substring(at);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: at + 1),
      ),
    );
    await tester.pump();
  }
}

/// [count] backspaces at the cursor.
Future<void> _backspace(WidgetTester tester, [int count = 1]) async {
  for (var i = 0; i < count; i++) {
    final text = _text(tester);
    final at = _cursor(tester);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text.substring(0, at - 1) + text.substring(at),
        selection: TextSelection.collapsed(offset: at - 1),
      ),
    );
    await tester.pump();
  }
}

void main() {
  late List<String?> values;
  late TextEditingController controller;

  Future<void> open(
    WidgetTester tester, {
    ValueChanged<String?>? submit,
  }) async {
    values = [];
    controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpWidgetInApp(
      tester,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: PhoneField(
          label: 'رقم الهاتف',
          controller: controller,
          onChanged: values.add,
          onSubmitted: submit,
        ),
      ),
    );
    await tester.tap(_input);
    await tester.pump();
  }

  testWidgets('typing 0791234567 groups as it goes, cursor at the end', (
    tester,
  ) async {
    await open(tester);
    final seen = <String>[];
    for (final key in '0791234567'.split('')) {
      await _type(tester, key);
      seen.add(controller.text);
      expect(_cursor(tester), controller.text.length);
    }
    expect(seen, [
      '',
      '7',
      '79',
      '79 1',
      '79 12',
      '79 123',
      '79 123 4',
      '79 123 45',
      '79 123 456',
      '79 123 4567',
    ]);
    // Only the last key makes a complete number.
    expect(values.whereType<String>(), ['+962791234567']);
    expect(values.last, '+962791234567');
  });

  testWidgets('a 10th digit is ignored', (tester) async {
    await open(tester);
    await _type(tester, '7912345678');
    expect(controller.text, '79 123 4567');
    expect(values.last, '+962791234567');
  });

  testWidgets('backspace across a space deletes the digit before it', (
    tester,
  ) async {
    await open(tester);
    await _type(tester, '791234567');
    await _backspace(tester, 4);
    expect(controller.text, '79 123');
    expect(values.last, isNull, reason: 'no longer complete');
    // The next backspace lands on the space: the 3 goes with it.
    await _backspace(tester);
    expect(controller.text, '79 12');
    await _backspace(tester, 4);
    expect(controller.text, '');
  });

  testWidgets('a digit typed in the middle keeps the cursor after it', (
    tester,
  ) async {
    await open(tester);
    await _type(tester, '79123456');
    // Cursor after "79 1".
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: controller.text,
        selection: const TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    await _type(tester, '0');
    expect(controller.text, '79 102 3456');
    expect(_cursor(tester), 5);
    expect(values.last, '+962791023456');
  });

  testWidgets('00962 and Arabic-Indic digits typed key by key', (tester) async {
    await open(tester);
    await _type(tester, '00962791234567');
    expect(controller.text, '79 123 4567');
    expect(values.last, '+962791234567');

    controller.clear();
    await tester.pump();
    await _type(tester, '٠٧٨٨٨٨٨٨٨٨');
    expect(controller.text, '78 888 8888');
    expect(values.last, '+962788888888');
  });

  testWidgets('numbers that are not Jordanian mobiles stay null', (
    tester,
  ) async {
    await open(tester);
    for (final number in ['064612345', '761234567', '791234']) {
      controller.clear();
      await tester.pump();
      values.clear();
      await _type(tester, number);
      expect(values.whereType<String>(), isEmpty, reason: number);
      expect(PhoneField.e164Of(controller), isNull, reason: number);
    }
  });

  testWidgets('submitting sends E.164, or null while incomplete', (
    tester,
  ) async {
    final submitted = <String?>[];
    await open(tester, submit: submitted.add);
    await _type(tester, '79123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    // Done closes the keyboard; the user taps back in to finish.
    await tester.tap(_input);
    await tester.pump();
    await _type(tester, '4567');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, [null, '+962791234567']);
  });
}
