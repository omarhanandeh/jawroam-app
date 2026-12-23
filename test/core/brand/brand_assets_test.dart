// The brand SVGs stay readable by flutter_svg, and the launcher, splash and
// notification PNGs drawn from them are in place (tool/gen_brand_images.py).

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/brand/brand_assets.dart';

void main() {
  // Every SVG in assets/brand/, so a file added later is checked too.
  final svgs = [
    for (final file in Directory('assets/brand').listSync())
      if (file.path.endsWith('.svg')) file.path,
  ]..sort();

  test('the brand SVGs include the ones the app uses', () {
    expect(
      svgs,
      containsAll([
        BrandAssets.logo,
        BrandAssets.logoAr,
        BrandAssets.logoOnNavy,
        BrandAssets.logoOnNavyAr,
        BrandAssets.symbolOnNavy,
      ]),
    );
  });

  for (final path in svgs) {
    test('$path gives its colours as fill attributes', () {
      final svg = File(path).readAsStringSync();
      // flutter_svg ignores <style> and draws class-styled shapes black. A
      // file exported again with CSS classes needs its fills inlined.
      expect(svg, isNot(contains('<style')));
      expect(svg, isNot(contains('class=')));
      expect(svg, contains('fill="#15a3a7"'), reason: 'the teal plane');
    });
  }

  const fullLogos = [
    BrandAssets.logo,
    BrandAssets.logoAr,
    BrandAssets.logoOnNavy,
    BrandAssets.logoOnNavyAr,
  ];

  test('the full logos share one viewBox', () {
    for (final path in fullLogos) {
      expect(
        File(path).readAsStringSync(),
        contains('viewBox="0 0 1920 537.362"'),
        reason: path,
      );
    }
    expect(
      File(BrandAssets.symbolOnNavy).readAsStringSync(),
      contains('viewBox="0 0 400 400"'),
    );
  });

  test('the logos on navy are white but for the teal plane', () {
    for (final (light, navy) in [
      (BrandAssets.logo, BrandAssets.logoOnNavy),
      (BrandAssets.logoAr, BrandAssets.logoOnNavyAr),
    ]) {
      expect(File(navy).readAsStringSync(), isNot(contains('#0b325e')));
      expect(
        File(navy).readAsStringSync().contains('fill="#ffffff"'),
        isTrue,
        reason: navy,
      );
      expect(File(light).readAsStringSync(), contains('fill="#0b325e"'));
      // On navy only the plane stays teal; "eSIM" is white too.
      expect(
        RegExp('fill="#15a3a7"').allMatches(File(navy).readAsStringSync()),
        hasLength(1),
        reason: navy,
      );
    }
  });

  // The symbol's first point, as "M x y" in each full logo.
  Offset symbolStart(String path) {
    final svg = File(path).readAsStringSync();
    final match = RegExp(r'<g id="symbol">\s*<path d="M(-?[\d.]+) (-?[\d.]+)')
        .firstMatch(svg)!;
    return Offset(double.parse(match[1]!), double.parse(match[2]!));
  }

  test(
    'symbolBoxInLogoAr is symbolBoxInLogo moved as the Arabic symbol is',
    () {
      final shift =
          symbolStart(BrandAssets.logoAr) - symbolStart(BrandAssets.logo);
      final box = BrandAssets.symbolBoxInLogo.shift(shift);
      const ar = BrandAssets.symbolBoxInLogoAr;
      expect(ar.left, closeTo(box.left, 0.01));
      expect(ar.top, closeTo(box.top, 0.01));
      expect(ar.width, closeTo(box.width, 0.001));
      expect(ar.height, closeTo(box.height, 0.001));
      for (final (light, navy) in [
        (BrandAssets.logo, BrandAssets.logoOnNavy),
        (BrandAssets.logoAr, BrandAssets.logoOnNavyAr),
      ]) {
        expect(symbolStart(navy), symbolStart(light), reason: navy);
      }
    },
  );

  test('symbolBoxInLogoFor picks the box by language', () {
    expect(
      BrandAssets.symbolBoxInLogoFor(const Locale('ar')),
      BrandAssets.symbolBoxInLogoAr,
    );
    expect(
      BrandAssets.symbolBoxInLogoFor(const Locale('en')),
      BrandAssets.symbolBoxInLogo,
    );
    expect(BrandAssets.logoFor(const Locale('ar')), BrandAssets.logoAr);
    expect(
      BrandAssets.logoOnNavyFor(const Locale('en')),
      BrandAssets.logoOnNavy,
    );
  });

  test('the generated PNGs exist', () {
    final files = [
      'assets/icon/app_icon.png',
      'assets/icon/app_icon_foreground.png',
      'assets/icon/app_icon_monochrome.png',
      'assets/icon/splash_symbol.png',
      'assets/icon/splash_android12.png',
      for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'])
        'android/app/src/main/res/drawable-$density/ic_stat_notification.png',
    ];
    for (final path in files) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('FCM shows pushes with the notification icon', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('@drawable/ic_stat_notification'));
    expect(manifest, contains('@color/notification_accent'));
  });
}
