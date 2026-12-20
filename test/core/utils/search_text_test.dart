import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/search_text.dart';

void main() {
  group('foldSearchText (API.md §2.5, ArabicText::normalize)', () {
    test('lower case, trimmed, one space between words', () {
      expect(foldSearchText('  Galaxy   S23  Ultra '), 'galaxy s23 ultra');
    });

    test('unifies alef, yaa, waw, taa marbuta and kaf', () {
      expect(foldSearchText('آيفون'), foldSearchText('ايفون'));
      expect(foldSearchText('أإآٱ'), 'اااا');
      expect(foldSearchText('ى ی ئ'), 'ي ي ي');
      expect(foldSearchText('ؤ'), 'و');
      expect(foldSearchText('شاشة'), 'شاشه');
      expect(foldSearchText('ک'), 'ك');
    });

    test('drops diacritics and tatweel', () {
      expect(foldSearchText('جـالاكسـي'), 'جالاكسي');
      expect(foldSearchText('تَصَفُّح'), 'تصفح');
    });

    test('Arabic-Indic digits become Western', () {
      expect(foldSearchText('آيفون ١٥'), 'ايفون 15');
      expect(foldSearchText('۱۶'), '16');
    });
  });
}
