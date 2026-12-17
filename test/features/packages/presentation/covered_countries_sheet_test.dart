import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/search_text.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/packages/presentation/widgets/covered_countries_sheet.dart';

CoveredCountry _c(String code, String name) =>
    CoveredCountry(code: code, name: name, flagUrl: null);

void main() {
  group('foldSearchText', () {
    test('folds case, alef, yaa, taa marbuta and diacritics', () {
      expect(foldSearchText('  GerMany '), 'germany');
      expect(foldSearchText('أإآٱا'), 'ااااا');
      expect(foldSearchText('مولدوفى'), 'مولدوفي');
      expect(foldSearchText('الجبل الأسودة'), 'الجبل الاسوده');
      expect(foldSearchText('فَرَنْسـا'), 'فرنسا');
    });
  });

  group('filterCoveredCountries', () {
    final list = [
      _c('DE', 'ألمانيا'),
      _c('FR', 'فرنسا'),
      _c('IT', 'إيطاليا'),
      _c('GB', 'United Kingdom'),
    ];
    List<String> codes(String q) => [
      for (final c in filterCoveredCountries(list, q)) c.code,
    ];

    test('an empty query keeps every country in order', () {
      expect(codes(''), ['DE', 'FR', 'IT', 'GB']);
      expect(codes('   '), ['DE', 'FR', 'IT', 'GB']);
    });

    test('matches part of the name, ignoring spelling variants', () {
      expect(codes('المان'), ['DE']);
      expect(codes('ايطا'), ['IT']);
      expect(codes('ا'), ['DE', 'FR', 'IT']);
      expect(codes('kingdom'), ['GB']);
    });

    test('matches the whole ISO code only', () {
      expect(codes('de'), ['DE']);
      expect(codes('FR'), ['FR']);
      expect(codes('f'), <String>[]);
    });
  });
}
