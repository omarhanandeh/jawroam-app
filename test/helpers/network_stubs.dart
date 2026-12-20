// Keeps whole-screen tests off the network: banner, hero and guide photos
// never load (the slides show their titles, the hero its gradient, guide
// images their loading box), flags draw a
// plain two-stripe SVG, web pages use [FakeWebEngine], and the promo
// carousel stays still so `pumpAndSettle` can finish.

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/hero_strip.dart';
import 'package:jawroam_app/core/widgets/promo_carousel.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';

import 'fake_web_engine.dart';

/// An image that never finishes loading.
class PendingImage extends ImageProvider<PendingImage> {
  const PendingImage();

  @override
  Future<PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PendingImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

const String _stubFlag =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 2">'
    '<rect width="2" height="1" fill="#0B325E"/>'
    '<rect y="1" width="2" height="1" fill="#00A6B4"/></svg>';

/// Installs the stubs for the current test and removes them after it.
void stubNetworkImages() {
  promoImageProvider = (_) => const PendingImage();
  heroImageProvider = (_) => const PendingImage();
  tutorialImageProvider = (_) => const PendingImage();
  flagSvgLoader = (_) => const SvgStringLoader(_stubFlag);
  PromoCarousel.autoAdvance = false;
  FakeWebEngine.reset();
  appWebEngineFactory = FakeWebEngine.new;
  addTearDown(() {
    appWebEngineFactory = WebViewEngine.new;
    promoImageProvider = CachedNetworkImageProvider.new;
    heroImageProvider = CachedNetworkImageProvider.new;
    tutorialImageProvider = CachedNetworkImageProvider.new;
    flagSvgLoader = SvgNetworkLoader.new;
    PromoCarousel.autoAdvance = true;
  });
}
