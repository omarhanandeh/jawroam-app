// Splash starts where the native splash ends: the symbol's 400-unit box at
// 120 dp in the middle of the screen, on the same navy, so there is no jump
// (flutter_native_splash.yaml, tool/gen_brand_images.py). It then lands on
// the full logo's own symbol.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/brand/brand_assets.dart';
import 'package:jawroam_app/features/splash/presentation/splash_screen.dart';

import '../../../helpers/golden.dart';

void main() {
  setUpAll(BrandPictures.preload);

  Rect nativeSymbol(WidgetTester tester) => Rect.fromCenter(
    center: (tester.view.physicalSize / tester.view.devicePixelRatio).center(
      Offset.zero,
    ),
    width: 120,
    height: 120,
  );

  for (final (locale, asset, box) in [
    (const Locale('en'), BrandAssets.logoOnNavy, BrandAssets.symbolBoxInLogo),
    // The Arabic logo has its symbol on the right: the symbol lands there.
    (
      const Locale('ar'),
      BrandAssets.logoOnNavyAr,
      BrandAssets.symbolBoxInLogoAr,
    ),
  ]) {
    testWidgets('the first frame is the native splash, '
        '${locale.languageCode}', (tester) async {
      useGoldenPhone(tester);
      await tester.pumpWidget(
        goldenApp(const SplashView(version: '1.0.0'), locale: locale),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, const Color(0xFF0B325E));
      expect(
        tester.getRect(find.byKey(SplashView.symbolKey)),
        nativeSymbol(tester),
      );
      expect(find.byKey(SplashView.logoKey), findsNothing);
      // Painted at once from the preloaded picture, not decoded later.
      expect(
        find.descendant(
          of: find.byKey(SplashView.symbolKey),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );

      // At 650 ms the symbol has landed and the logo is still fading in.
      await tester.pump(const Duration(milliseconds: 650));
      final logo = tester.getRect(find.byKey(SplashView.logoKey));
      expect(
        tester.widget<BrandPicture>(find.byKey(SplashView.logoKey)).asset,
        asset,
      );
      final symbol = tester.getRect(find.byKey(SplashView.symbolKey));
      final unit = logo.width / BrandAssets.logoViewBoxWidth;
      final end = Rect.fromLTWH(
        logo.left + box.left * unit,
        logo.top + box.top * unit,
        box.width * unit,
        box.height * unit,
      );
      expect(symbol.left, closeTo(end.left, 0.01));
      expect(symbol.top, closeTo(end.top, 0.01));
      expect(symbol.width, closeTo(end.width, 0.01));

      // The end: only the full logo.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(SplashView.symbolKey), findsNothing);
      expect(find.byKey(SplashView.logoKey), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('with reduced motion the symbol stays put', (tester) async {
    useGoldenPhone(tester);
    await tester.pumpWidget(
      goldenApp(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: SplashView(version: '1.0.0'),
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 550));
    expect(
      tester.getRect(find.byKey(SplashView.symbolKey)),
      nativeSymbol(tester),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
