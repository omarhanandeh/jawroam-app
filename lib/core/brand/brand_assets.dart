// The brand logos in assets/brand/: [BrandAssets.logo] on light
// backgrounds, [BrandAssets.logoOnNavy] (the same in white) on navy, each
// with an Arabic version ([BrandAssets.logoAr], [BrandAssets.logoOnNavyAr])
// for an Arabic app, and [BrandAssets.symbolOnNavy] (the J with the paper
// plane) where only the symbol fits, in both languages. The launcher icons, native splash and notification icon are
// PNGs drawn from the symbol by tool/gen_brand_images.py.
//
// The SVGs give their colours as fill attributes: flutter_svg ignores
// <style>, and would draw class-styled shapes black
// (test/core/brand/brand_assets_test.dart checks).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

abstract final class BrandAssets {
  /// The full logo, navy with a teal plane and "eSIM", for light
  /// backgrounds.
  static const String logo = 'assets/brand/logo.svg';

  /// The full logo in white with a teal plane, for navy backgrounds.
  static const String logoOnNavy = 'assets/brand/mobile-splash-02.svg';

  /// [logo] with the Arabic wordmark, the symbol on its right.
  static const String logoAr = 'assets/brand/logo-ar.svg';

  /// [logoAr] in white with a teal plane and "eSIM", for navy backgrounds.
  static const String logoOnNavyAr = 'assets/brand/mobile-splash-02-ar.svg';

  /// The symbol alone in white with a teal plane, for navy backgrounds.
  static const String symbolOnNavy = 'assets/brand/mobile-splash-01.svg';

  /// [logo], or [logoAr] when [locale] is Arabic.
  static String logoFor(Locale locale) => _isArabic(locale) ? logoAr : logo;

  /// [logoOnNavy], or [logoOnNavyAr] when [locale] is Arabic.
  static String logoOnNavyFor(Locale locale) =>
      _isArabic(locale) ? logoOnNavyAr : logoOnNavy;

  /// [symbolBoxInLogo], or [symbolBoxInLogoAr] when [locale] is Arabic.
  static Rect symbolBoxInLogoFor(Locale locale) =>
      _isArabic(locale) ? symbolBoxInLogoAr : symbolBoxInLogo;

  static bool _isArabic(Locale locale) => locale.languageCode == 'ar';

  /// Width over height of all four full logos (viewBox 1920×537.362).
  static const double logoAspectRatio = 1920 / 537.362;

  /// Where [symbolOnNavy]'s 400-unit viewBox sits inside the full logo, in
  /// the logo's units: the symbol file is the logo's symbol scaled by
  /// 0.70817 and moved, so this box laid over the logo covers its symbol
  /// exactly.
  static const Rect symbolBoxInLogo = Rect.fromLTWH(
    -30.647,
    -14.682,
    564.835,
    564.835,
  );

  /// [symbolBoxInLogo] for [logoAr] and [logoOnNavyAr]: their symbol is the
  /// same, moved by (1341.812, 0.947) to the right end.
  static const Rect symbolBoxInLogoAr = Rect.fromLTWH(
    1311.165,
    -13.735,
    564.835,
    564.835,
  );

  /// The full logos' viewBox width, the unit of [symbolBoxInLogo].
  static const double logoViewBoxWidth = 1920;
}

/// Brand SVGs decoded ahead of time, so [BrandPicture] can paint them in
/// the very first frame. An [SvgPicture] decodes asynchronously and is
/// blank for at least one frame: on Splash that would flash between the
/// native splash and Flutter's.
abstract final class BrandPictures {
  static final Map<String, PictureInfo> _pictures = {};

  /// Decodes [assets] (by default the ones that Splash shows, in either
  /// language) once. `main` awaits it before `runApp`.
  static Future<void> preload([
    List<String> assets = const [
      BrandAssets.symbolOnNavy,
      BrandAssets.logoOnNavy,
      BrandAssets.logoOnNavyAr,
    ],
  ]) async {
    await Future.wait([
      for (final asset in assets)
        if (!_pictures.containsKey(asset))
          vg
              .loadPicture(SvgAssetLoader(asset), null)
              .then((info) => _pictures[asset] = info),
    ]);
  }

  static PictureInfo? _of(String asset) => _pictures[asset];
}

/// A brand SVG fitted into [width]×[height] like [SvgPicture]
/// (`BoxFit.contain`, centred). Painted at once when [BrandPictures]
/// preloaded it, otherwise an [SvgPicture].
class BrandPicture extends StatelessWidget {
  const BrandPicture(this.asset, {super.key, this.width, this.height});

  final String asset;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final info = BrandPictures._of(asset);
    if (info == null) {
      return SvgPicture.asset(
        asset,
        width: width,
        height: height,
        excludeFromSemantics: true,
      );
    }
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _PicturePainter(info)),
    );
  }
}

class _PicturePainter extends CustomPainter {
  _PicturePainter(this.info);

  final PictureInfo info;

  @override
  void paint(Canvas canvas, Size size) {
    final source = info.size;
    if (source.isEmpty || size.isEmpty) return;
    final scale = math.min(
      size.width / source.width,
      size.height / source.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - source.width * scale) / 2,
        (size.height - source.height * scale) / 2,
      )
      ..scale(scale)
      ..drawPicture(info.picture)
      ..restore();
  }

  @override
  bool shouldRepaint(_PicturePainter oldDelegate) => oldDelegate.info != info;
}
