// Jordanian mobile numbers (API.md §4, "Phone input on every endpoint").
//
// The app only takes Jordanian numbers: the field shows a fixed +962 block,
// and the user types the 9 local digits (`79 123 4567`). It accepts what
// people type or paste, `791234567`, `0791234567`, `+962791234567` or
// `00962 79 123 4567`, also in Arabic-Indic digits, and sends E.164.

import 'package:flutter/services.dart';

/// Normalising, checking and formatting Jordanian mobile numbers.
abstract final class JordanPhone {
  /// The country calling code, without `+`.
  static const String callingCode = '962';

  /// The local number has 9 digits: `7`, then `7`, `8` or `9` (Zain, Orange,
  /// Umniah), then 7 more.
  static const int localLength = 9;

  static final RegExp _mobile = RegExp(r'^7[789][0-9]{7}$');

  /// Western digits for Arabic-Indic (`٠`–`٩`) and Persian (`۰`–`۹`) ones,
  /// with everything else that isn't a digit or `+` removed.
  static String _digitsAndPlus(String input) {
    final out = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x30 && rune <= 0x39 || rune == 0x2B) {
        out.writeCharCode(rune);
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0);
      }
    }
    return out.toString();
  }

  /// How many leading digits of [digits] are an international prefix or the
  /// trunk `0`, which the local number leaves out.
  ///
  /// [plus] says the input had a `+`. Without one, a leading `962` counts as
  /// the country code only when there are more than 9 digits, so a number
  /// being typed digit by digit is never cut.
  static int _prefixLength(String digits, {required bool plus}) {
    var i = 0;
    var international = plus;
    if (digits.startsWith('00')) {
      i = 2;
      international = true;
    }
    final rest = digits.substring(i);
    if (rest.startsWith(callingCode) &&
        (international || rest.length > localLength)) {
      i += callingCode.length;
    }
    if (digits.startsWith('0', i)) i += 1;
    return i;
  }

  /// The local digits of [input], at most 9: `+962 79 123 4567`,
  /// `0791234567` and `791234567` all give `791234567`. Incomplete input
  /// gives what there is so far.
  static String localDigits(String input) {
    final raw = _digitsAndPlus(input);
    final digits = raw.replaceAll('+', '');
    final local = digits.substring(
      _prefixLength(digits, plus: raw.contains('+')),
    );
    return local.length > localLength ? local.substring(0, localLength) : local;
  }

  /// Whether [input] is a complete Jordanian mobile number.
  static bool isValid(String input) => _mobile.hasMatch(localDigits(input));

  /// [input] in E.164 (`+962791234567`), or `null` when it isn't a complete
  /// Jordanian mobile number.
  static String? toE164(String input) {
    final local = localDigits(input);
    return _mobile.hasMatch(local) ? '+$callingCode$local' : null;
  }

  /// The local digits grouped as in the hint `7X XXX XXXX`: `79 123 4567`.
  /// Partial numbers are grouped as far as they go (`79 12`).
  static String format(String input) => _group(localDigits(input));

  static String _group(String local) {
    final out = StringBuffer();
    for (var i = 0; i < local.length; i++) {
      if (i == 2 || i == 5) out.write(' ');
      out.write(local[i]);
    }
    return out.toString();
  }

  /// Where the cursor goes in [_group]'s output after [digits] digits.
  static int _offsetAfter(int digits) {
    if (digits <= 0) return 0;
    return digits + (digits > 2 ? 1 : 0) + (digits > 5 ? 1 : 0);
  }
}

/// Keeps a phone field to the formatted local number (`79 123 4567`) as the
/// user types, deletes or pastes, leaving the cursor after the same digit.
class JordanPhoneInputFormatter extends TextInputFormatter {
  const JordanPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final raw = JordanPhone._digitsAndPlus(text);
    final digits = raw.replaceAll('+', '');
    final prefix = JordanPhone._prefixLength(digits, plus: raw.contains('+'));
    final local = JordanPhone.localDigits(text);

    // Deleting a space deletes the digit before it, so backspace never gets
    // stuck on a separator.
    var editedText = text;
    var cursor = newValue.selection.isValid
        ? newValue.selection.baseOffset
        : text.length;
    final deletedOneChar =
        oldValue.text.length == text.length + 1 &&
        oldValue.selection.isCollapsed &&
        oldValue.selection.baseOffset == cursor + 1 &&
        oldValue.text[cursor] == ' ' &&
        cursor > 0;
    if (deletedOneChar) {
      editedText = text.substring(0, cursor - 1) + text.substring(cursor);
      cursor -= 1;
      return _value(JordanPhone.localDigits(editedText), editedText, cursor);
    }
    return _value(local, text, cursor, prefix: prefix);
  }

  TextEditingValue _value(
    String local,
    String text,
    int cursor, {
    int? prefix,
  }) {
    final before = JordanPhone._digitsAndPlus(
      text.substring(0, cursor.clamp(0, text.length)),
    ).replaceAll('+', '').length;
    final strip =
        prefix ??
        () {
          final raw = JordanPhone._digitsAndPlus(text);
          return JordanPhone._prefixLength(
            raw.replaceAll('+', ''),
            plus: raw.contains('+'),
          );
        }();
    final digitsBefore = (before - strip).clamp(0, local.length);
    final formatted = JordanPhone._group(local);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: JordanPhone._offsetAfter(digitsBefore),
      ),
    );
  }
}
