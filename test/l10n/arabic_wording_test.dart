// The Arabic strings keep one voice: informal Jordanian, and one word for
// the customer's phone.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final arb = jsonDecode(
    File('lib/l10n/app_ar.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final strings = {
    for (final MapEntry(:key, :value) in arb.entries)
      if (!key.startsWith('@') && value is String) key: value,
  };

  test('the customer’s phone is "موبايلك", never "جوالك"', () {
    // "بيانات الجوال" stays: it's the name of the phone's own setting.
    final other = RegExp('جوال(ك|ي)');
    expect({
      for (final MapEntry(:key, :value) in strings.entries)
        if (other.hasMatch(value)) key: value,
    }, isEmpty);
    expect(strings['checkoutEsimSheetTitle'], contains('موبايلك'));
    expect(strings['checkoutEsimSheetConfirm'], startsWith('موبايلي'));
    expect(strings['checkoutEsimSheetCheck'], 'افحص موبايلي');
  });

  test('no formal phrasing', () {
    final formal = RegExp('يرجى|الرجاء|لم يعد|يلزم|مدعوماً|سوف ');
    expect({
      for (final MapEntry(:key, :value) in strings.entries)
        if (formal.hasMatch(value)) key: value,
    }, isEmpty);
  });

  test('the forced-update screen speaks Jordanian', () {
    expect(strings['updateRequiredTitle'], 'لازم تحدّث التطبيق');
    expect(
      strings['updateRequiredSubtitle'],
      'هالنسخة ما عادت شغّالة. حدّث جوروم من المتجر عشان تكمّل.',
    );
    expect(strings['updateRequiredAction'], 'حدّث التطبيق');
  });
}
