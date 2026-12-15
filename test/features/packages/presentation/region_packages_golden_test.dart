// Golden images of a region's packages, in Arabic and English, at 390×844
// with the tab bar: 03 with a supported phone, its Unlimited tab, 03a (not
// supported), 03b (compat unknown) and the covered-countries sheet.
// Compared with the Stitch frames "باقات أوروبا الإقليمية" `5e4d1421`,
// `8704018e` and `d7d1d2b0` (the last two have swapped labels, PLAN §0 #8).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/app_shell.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/hero_strip.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/features/packages/presentation/widgets/covered_countries_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

final _photo = File('test/fixtures/hero_photo.jpg').readAsBytesSync();

/// A flag of three stripes, [vertical] or not.
String _tricolour(List<String> colours, {bool vertical = false}) {
  final rects = [
    for (final (i, c) in colours.indexed)
      vertical
          ? '<rect x="${i * 300}" width="300" height="600" fill="$c"/>'
          : '<rect y="${i * 200}" width="900" height="200" fill="$c"/>',
  ];
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 600">'
      '${rects.join()}</svg>';
}

/// Simple flags for the first countries of the fixture; the others get a
/// neutral flag.
final _flags = {
  'de': _tricolour(['#000000', '#DD0000', '#FFCE00']),
  'fr': _tricolour(['#0055A4', '#FFFFFF', '#EF4135'], vertical: true),
  'it': _tricolour(['#009246', '#FFFFFF', '#CE2B37'], vertical: true),
  'es': _tricolour(['#AA151B', '#F1BF00', '#AA151B']),
  'nl': _tricolour(['#AE1C28', '#FFFFFF', '#21468B']),
  'tr':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
      '<rect fill="#E30A17" height="800" width="1200"/>'
      '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
      '<circle cx="475" cy="400" fill="#E30A17" r="160"/></svg>',
  'gb': _tricolour(['#012169', '#C8102E', '#012169']),
  'pt': _tricolour(['#046A38', '#DA291C', '#DA291C'], vertical: true),
  'be': _tricolour(['#000000', '#FDDA24', '#EF3340'], vertical: true),
  'at': _tricolour(['#ED2939', '#FFFFFF', '#ED2939']),
};
final _neutral = _tricolour(['#CBD5E1', '#E2E8F0', '#CBD5E1']);

String _flagFor(String url) {
  final code = Uri.parse(url).pathSegments.last.split('.').first;
  return _flags[code] ?? _neutral;
}

void main() {
  late RemoteAppConfig config;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
    config = await MockFixtures().data(
      'app_config.json',
      RemoteAppConfig.fromJson,
    );
  });

  Future<void> open(
    WidgetTester tester,
    Locale locale,
    CompatState compat,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: config,
      overrides: [compatStateProvider.overrideWithValue(compat)],
    );
    heroImageProvider = (_) => MemoryImage(_photo);
    flagSvgLoader = (url) => SvgStringLoader(_flagFor(url));
    await app.go('/store/region/europe');
    await pumpUntilPainted(tester);
    await tester.pumpAndSettle();
  }

  const supported = CompatState(
    status: CompatStatus.supported,
    deviceName: 'iPhone 15 Pro',
  );
  const unsupported = CompatState(
    status: CompatStatus.unsupported,
    deviceName: 'Galaxy A14',
  );

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('03 region packages, $lang', (tester) async {
      await open(tester, locale, supported);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('03_region_packages', locale)),
      );
    });

    testWidgets('03 Unlimited tab, $lang', (tester) async {
      await open(tester, locale, supported);
      await tester.tap(find.text(lang == 'ar' ? 'غير محدودة' : 'Unlimited'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('03_region_unlimited', locale)),
      );
    });

    testWidgets('03a not supported, $lang', (tester) async {
      await open(tester, locale, unsupported);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('03a_not_supported', locale)),
      );
    });

    testWidgets('03b compat unknown, $lang', (tester) async {
      await open(tester, locale, CompatState.unknown);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('03b_compat_unknown', locale)),
      );
    });

    testWidgets('03 covered-countries sheet, $lang', (tester) async {
      await open(tester, locale, supported);
      await tester.tap(find.byType(CoveredCountriesButton));
      await pumpUntilPainted(tester);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenFile('03_covered_countries_sheet', locale)),
      );
    });
  }
}
