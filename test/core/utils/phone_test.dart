import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/phone.dart';

/// Applies [JordanPhoneInputFormatter] to an edit from [old] (cursor at
/// [oldCursor], default the end) to [text] (cursor at [cursor]).
TextEditingValue _edit(
  String old,
  String text, {
  int? oldCursor,
  int? cursor,
}) => const JordanPhoneInputFormatter().formatEditUpdate(
  TextEditingValue(
    text: old,
    selection: TextSelection.collapsed(offset: oldCursor ?? old.length),
  ),
  TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: cursor ?? text.length),
  ),
);

void main() {
  group('JordanPhone', () {
    test('accepts 79…, 079…, +962… and 00962…, and outputs E.164', () {
      for (final input in [
        '791234567',
        '0791234567',
        '+962791234567',
        '+962 79 123 4567',
        '+9620791234567',
        '00962791234567',
        '962791234567',
        '079-123-4567',
        ' 79 123 4567 ',
        '٠٧٩١٢٣٤٥٦٧',
        '+٩٦٢٧٩١٢٣٤٥٦٧',
      ]) {
        expect(JordanPhone.localDigits(input), '791234567', reason: input);
        expect(JordanPhone.toE164(input), '+962791234567', reason: input);
        expect(JordanPhone.isValid(input), isTrue, reason: input);
      }
    });

    test('every operator prefix is a mobile', () {
      expect(JordanPhone.toE164('771234567'), '+962771234567');
      expect(JordanPhone.toE164('781234567'), '+962781234567');
      expect(JordanPhone.toE164('791234567'), '+962791234567');
    });

    test('incomplete or non-mobile numbers have no E.164', () {
      for (final input in [
        '',
        '7',
        '79123456',
        '761234567', // Not a mobile prefix.
        '64123456', // A landline.
        '+1 202 555 0100',
        'abc',
      ]) {
        expect(JordanPhone.toE164(input), isNull, reason: input);
        expect(JordanPhone.isValid(input), isFalse, reason: input);
      }
    });

    test('stops at 9 local digits', () {
      expect(JordanPhone.localDigits('7912345678999'), '791234567');
    });

    test('962 typed without + is a country code only with more than 9 '
        'digits', () {
      expect(JordanPhone.localDigits('962'), '962');
      expect(JordanPhone.localDigits('9627912'), '9627912');
      expect(JordanPhone.localDigits('9627912345'), '7912345');
    });

    test('formats as 7X XXX XXXX, partly while typing', () {
      expect(JordanPhone.format('+962791234567'), '79 123 4567');
      expect(JordanPhone.format('7'), '7');
      expect(JordanPhone.format('79'), '79');
      expect(JordanPhone.format('791'), '79 1');
      expect(JordanPhone.format('79123'), '79 123');
      expect(JordanPhone.format('791234'), '79 123 4');
      expect(JordanPhone.format(''), '');
    });
  });

  group('JordanPhoneInputFormatter', () {
    test('groups digits as they are typed', () {
      expect(_edit('79', '791').text, '79 1');
      expect(_edit('79 1', '79 1').selection.baseOffset, 4);
      expect(_edit('79 12', '79 123').text, '79 123');
      expect(_edit('79 123', '79 1234').text, '79 123 4');
    });

    test('the leading 0 is dropped', () {
      final value = _edit('', '0');
      expect(value.text, '');
      expect(_edit('', '07').text, '7');
      expect(_edit('', '0791234567').text, '79 123 4567');
    });

    test('a pasted +962 number becomes the local number', () {
      final value = _edit('', '+962 79 123 4567');
      expect(value.text, '79 123 4567');
      expect(value.selection.baseOffset, value.text.length);
    });

    test('ignores letters and extra digits', () {
      expect(_edit('', '79a1').text, '79 1');
      expect(_edit('79 123 4567', '79 123 45678').text, '79 123 4567');
    });

    test('keeps the cursor after the same digit when editing inside', () {
      // Insert "5" after "79 1": "79 15|23 4567" → digits 7915234567 → 9 max.
      final value = _edit('79 123 456', '79 1523 456', oldCursor: 4, cursor: 5);
      expect(value.text, '79 152 3456');
      expect(value.selection.baseOffset, 5, reason: 'after the inserted 5');
    });

    test('backspace over a space deletes the digit before it', () {
      // "79 |1" → backspace removes the space at index 2.
      final value = _edit('79 1', '791', oldCursor: 3, cursor: 2);
      expect(value.text, '71');
      expect(value.selection.baseOffset, 1);
    });

    test('backspace at the end deletes the last digit', () {
      expect(_edit('79 123', '79 12').text, '79 12');
      expect(_edit('79 1', '79 ').text, '79');
    });
  });
}
