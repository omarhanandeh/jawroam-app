// The promo banners on the Store (PLAN §3 `PromoCarousel`; Stitch 01).
//
// Slides are 88% of the width and 96px high, with radius 12 and a 12px gap.
// Each snaps to the start edge, so the next one peeks in at the end. In
// Arabic the slides run right to left. Dots under the slides: the active one
// is a 20×6 `accent` pill, the others 6×6 `outlineVariant`.
//
// It moves to the next slide every 5s and wraps around after the last. A
// finger on the carousel pauses it, and it waits a full interval after the
// finger lifts. It also stops while its tab is hidden (TickerMode).
//
// The banners from the API are images. Until an image loads, or when it
// fails, a slide shows its title on one of the three Stitch 01 backgrounds
// (navy, cyan tint, warm), chosen by position.
//
// Feature-free: the Store maps `HomeBanner`s to [PromoSlide]s and handles the
// taps (T-1.5, `StoreBannerCarousel`).

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../../l10n/app_localizations.dart';

/// One banner.
class PromoSlide {
  const PromoSlide({required this.imageUrl, required this.title, this.onTap});

  final String imageUrl;

  /// Shown when the image is missing, and read by screen readers.
  final String title;

  /// `null` makes the slide inert.
  final VoidCallback? onTap;
}

/// Loads a slide's image. Tests replace it to avoid the network.
@visibleForTesting
ImageProvider Function(String url) promoImageProvider =
    CachedNetworkImageProvider.new;

class PromoCarousel extends StatefulWidget {
  const PromoCarousel({
    super.key,
    required this.slides,
    this.interval = const Duration(seconds: 5),
  });

  final List<PromoSlide> slides;

  /// How long each slide stays before the carousel moves on.
  final Duration interval;

  static const double height = 96;

  /// Whether carousels move on their own. Tests of whole screens turn it
  /// off: a carousel that keeps moving never lets `pumpAndSettle` finish.
  @visibleForTesting
  static bool autoAdvance = true;

  /// A slide's width, as a share of the carousel's.
  static const double slideFraction = 0.88;
  static const double gap = 12;
  static const Duration _move = Duration(milliseconds: 450);

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  PageController? _controller;
  double? _viewportFraction;
  Timer? _timer;
  int _page = 0;
  bool _touching = false;
  bool _visible = true;

  int get _count => widget.slides.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs of the shell run with tickers off: no need to advance.
    _visible = TickerMode.valuesOf(context).enabled;
    _restart();
  }

  @override
  void didUpdateWidget(PromoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= _count) _page = 0;
    if (oldWidget.slides.length != _count ||
        oldWidget.interval != widget.interval) {
      _restart();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    if (!PromoCarousel.autoAdvance || _count < 2 || _touching || !_visible) {
      return;
    }
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  void _advance() {
    final controller = _controller;
    if (!mounted || controller == null || !controller.hasClients) return;
    final next = (_page + 1) % _count;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(next);
    } else {
      controller.animateToPage(
        next,
        duration: PromoCarousel._move,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _setTouching(bool touching) {
    if (_touching == touching) return;
    _touching = touching;
    _restart();
  }

  /// A controller whose pages are one slide plus the gap wide, so with
  /// `padEnds: false` each slide starts at the start edge.
  PageController _controllerFor(double width) {
    final fraction =
        (width * PromoCarousel.slideFraction + PromoCarousel.gap) / width;
    final current = _controller;
    if (current != null && _viewportFraction == fraction) return current;
    _viewportFraction = fraction;
    final controller = PageController(
      viewportFraction: fraction,
      initialPage: _page,
    );
    _controller = controller;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return controller;
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: PromoCarousel.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final controller = _controllerFor(constraints.maxWidth);
              return Listener(
                onPointerDown: (_) => _setTouching(true),
                onPointerUp: (_) => _setTouching(false),
                onPointerCancel: (_) => _setTouching(false),
                child: PageView.builder(
                  controller: controller,
                  padEnds: false,
                  itemCount: _count,
                  onPageChanged: (page) => setState(() => _page = page),
                  itemBuilder: (context, index) {
                    final slide = widget.slides[index];
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: PromoCarousel.gap,
                      ),
                      // Only the slide in view is read: the next one peeks
                      // in at the edge, too narrow to touch (T-R.4).
                      // Screen readers move between slides by scrolling.
                      child: ExcludeSemantics(
                        excluding: index != _page,
                        child: Semantics(
                          button: slide.onTap != null,
                          label: t.promoCarouselSlideLabel(
                            slide.title,
                            index + 1,
                            _count,
                          ),
                          onTap: slide.onTap,
                          excludeSemantics: true,
                          child: _Slide(slide: slide, variant: index % 3),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        if (_count > 1) ...[
          const SizedBox(height: 10),
          _Dots(count: _count, active: _page),
        ],
      ],
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.slide, required this.variant});

  final PromoSlide slide;

  /// Which fallback background: 0 navy, 1 cyan tint, 2 warm.
  final int variant;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    final fallback = _Fallback(title: slide.title, variant: variant);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        // Tailwind `shadow-sm`, as on the 01 slides.
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: promoImageProvider(slide.imageUrl),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
                  frame == null && !wasSynchronouslyLoaded ? fallback : child,
              errorBuilder: (context, error, stack) => fallback,
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: slide.onTap),
            ),
          ],
        ),
      ),
    );
  }
}

/// The title on a Stitch 01 background, for a slide without its image.
class _Fallback extends StatelessWidget {
  const _Fallback({required this.title, required this.variant});

  final String title;
  final int variant;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (decoration, textColor, icon, iconColor) = switch (variant) {
      0 => (
        BoxDecoration(gradient: colors.navyGradient),
        colors.surface,
        Symbols.sim_card,
        colors.accent,
      ),
      1 => (
        BoxDecoration(color: colors.cyanTint),
        colors.primary,
        Symbols.public,
        colors.accent,
      ),
      _ => (
        // Stitch's #FFF6E5: gold glow at 18% on white.
        BoxDecoration(
          color: Color.alphaBlend(
            colors.goldGlow.withValues(alpha: 0.18),
            colors.surface,
          ),
        ),
        colors.primary,
        Symbols.flight,
        colors.gold,
      ),
    };
    return DecoratedBox(
      decoration: decoration,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headlineMd.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(icon, size: 48, weight: 400, color: iconColor),
          ],
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.active});

  final int count;
  final int active;

  static const double _size = 6;
  static const double _activeWidth = 20;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);
    // The slides announce their position; the dots are decoration.
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              key: ValueKey('promoDot$i'),
              duration: duration,
              curve: Curves.easeOut,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == active ? _activeWidth : _size,
              height: _size,
              decoration: BoxDecoration(
                color: i == active ? colors.accent : colors.outlineVariant,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
        ],
      ),
    );
  }
}
