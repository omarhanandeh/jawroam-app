// The brand SVGs stay readable by flutter_svg, and the launcher, splash and
// notification PNGs drawn from them are in place (tool/gen_brand_images.py).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/brand/brand_assets.dart';

void main() {
  const svgs = [
    BrandAssets.logo,
    BrandAssets.logoOnNavy,
    BrandAssets.symbolOnNavy,
  ];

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

  test('the full logos share one viewBox', () {
    for (final path in [BrandAssets.logo, BrandAssets.logoOnNavy]) {
      expect(
        File(path).readAsStringSync(),
        contains('viewBox="0 0 1920 537.362"'),
      );
    }
    expect(
      File(BrandAssets.symbolOnNavy).readAsStringSync(),
      contains('viewBox="0 0 400 400"'),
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
