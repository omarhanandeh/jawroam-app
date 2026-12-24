// Splash (00), from the Stitch frame "شاشة البداية (داكن)": a navy radial
// gradient with a faint globe pattern and a teal glow, the full logo on navy
// (assets/brand/mobile-splash-02.svg, in place of the frame's emblem and
// wordmark), a divider, the tagline, then a dot loader, a thin progress bar
// and the app version at the bottom. It starts from the native splash's
// symbol (see [SplashView]).
//
// It loads `/app-config` (waiting at most 5 s for it) and the stored session (checked with `GET /auth/me`
// when there's a token, see SessionNotifier.restore), then goes to `from` or
// the Store, to update-required when this version is below
// `min_app_version`, or to login with the server's message when the account
// is suspended. It also starts this phone's eSIM check in the background.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/brand/brand_assets.dart';
import '../../../core/config/app_config_provider.dart';
import '../../../core/config/update_required_provider.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../l10n/app_localizations.dart';
import '../../device_check/data/device_check_providers.dart';

/// The Splash route: shows [SplashView] while it loads, then routes.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.from});

  /// Where to go afterwards (from the router's "Splash first" redirect).
  /// Ignored unless [AppRoutes.safeFrom] accepts it.
  final String? from;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    // Neither throws, and each waits at most 5 s: a failed or slow
    // `/app-config` keeps the defaults and the app continues (PLAN §0.1);
    // the config is then tried again in the background, and the router
    // checks the minimum version when it arrives.
    final (config, _) = await (
      ref.read(remoteAppConfigProvider.notifier).loadForSplash(),
      ref.read(sessionProvider.notifier).restore(),
    ).wait;
    if (!mounted) return;

    final client = ref.read(clientInfoProvider);
    if (config.isUpdateRequired(client.appVersion, client.platform)) {
      // The router sends every route to /update-required from now on.
      ref.read(updateRequiredProvider.notifier).require();
      return;
    }
    // This phone's eSIM support for the compat banners, at most once a day
    // (API.md §3.7). In the background: routing doesn't wait for it.
    unawaited(ref.read(deviceCheckProvider.notifier).checkIfStale());
    final from = AppRoutes.safeFrom(widget.from);
    final session = ref.read(sessionProvider);
    if (session is SessionGuest && session.reason != null) {
      context.go(AppRoutes.loginLocation(from: from, reason: session.reason));
      return;
    }
    context.go(from ?? AppRoutes.store);
  }

  @override
  Widget build(BuildContext context) {
    return SplashView(version: ref.watch(clientInfoProvider).appVersion);
  }
}

/// Splash's look, without any loading. [animate] is `false` in golden
/// tests, which shows the end of the intro and freezes the loader at a
/// fixed frame.
///
/// The first frame matches the native splash (flutter_native_splash.yaml):
/// flat navy with [BrandAssets.symbolOnNavy] at 120 dp in the middle of the
/// screen, so the switch from it doesn't flash or jump. The symbol then
/// moves onto the symbol of the full logo, which fades in over it, and the
/// gradient, glow, tagline and loader fade in. With reduced motion the
/// symbol stays put and crossfades into the logo.
class SplashView extends StatefulWidget {
  const SplashView({super.key, required this.version, this.animate = true});

  /// Shown as "v1.0.0".
  final String version;
  final bool animate;

  /// The moving symbol, for tests.
  @visibleForTesting
  static const Key symbolKey = ValueKey('splash-symbol');

  /// The full logo, for tests.
  @visibleForTesting
  static const Key logoKey = ValueKey('splash-logo');

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with TickerProviderStateMixin {
  /// One 4 s cycle drives the loop: the glow pulses once, the dots bounce
  /// (1.4 s in CSS, here 4 s / 3 ≈ 1.33 s) and the bar runs twice (2 s).
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
    // A frame close to the Stitch screenshot when frozen.
    value: 0.3,
  );

  /// The intro from the native splash to the full layout, once.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    value: widget.animate ? 0 : 1,
  );

  /// The symbol's move onto the logo.
  late final Animation<double> _move = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.1, 0.6, curve: Curves.easeInOutCubic),
  );

  /// The full logo fading in over the symbol.
  late final Animation<double> _logo = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.45, 0.7, curve: Curves.easeOut),
  );

  /// Everything else: gradient, pattern, glow, tagline and footer.
  late final Animation<double> _rest = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.35, 1, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller.repeat();
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: _Splash.nativeNavy,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _Layout(
            constraints.biggest,
            Localizations.localeOf(context),
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              FadeTransition(
                opacity: _rest,
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: colors.splashGradient),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const _Pattern(),
                      _Glow(animation: _controller),
                    ],
                  ),
                ),
              ),
              _Brand(
                layout: layout,
                move: _move,
                logo: _logo,
                reduceMotion: reduceMotion,
              ),
              Positioned(
                top: layout.logo.bottom + 24,
                left: 24,
                right: 24,
                child: FadeTransition(opacity: _rest, child: const _Tagline()),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FadeTransition(
                      opacity: _rest,
                      child: _Footer(
                        animation: _controller,
                        version: widget.version,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Colours and sizes that only Splash uses (Tailwind teal and slate in the
/// frame).
abstract final class _Splash {
  /// The native splash's colour (`color` in flutter_native_splash.yaml).
  static const Color nativeNavy = Color(0xFF0B325E);

  /// The native splash's symbol: the 400-unit box of
  /// [BrandAssets.symbolOnNavy] at 120 dp, centred on the screen
  /// (`SPLASH_SYMBOL_DP` in tool/gen_brand_images.py).
  static const double nativeSymbolSize = 120;

  /// The full logo's width, at most.
  static const double logoWidth = 264;

  /// `#14B8A6`: glow and the outer loader dots.
  static const Color teal = Color(0xFF14B8A6);

  /// Tailwind teal-300: the middle loader dot and the pattern.
  static const Color teal300 = Color(0xFF5EEAD4);

  /// Tailwind teal-400 (`#2DD4BF`): the divider.
  static const Color teal400 = Color(0xFF2DD4BF);

  /// Tailwind slate-400 at 70 %: the version.
  static const Color version = Color(0xB394A3B8);
}

/// Where the symbol starts (the native splash's) and where the logo ends,
/// for the logo in [locale]'s language: the Arabic logo has its symbol on
/// the right.
class _Layout {
  _Layout(Size screen, Locale locale)
    : logoAsset = BrandAssets.logoOnNavyFor(locale),
      symbolStart = Rect.fromCenter(
        center: screen.center(Offset.zero),
        width: _Splash.nativeSymbolSize,
        height: _Splash.nativeSymbolSize,
      ),
      logo = _logoRect(screen) {
    final unit = logo.width / BrandAssets.logoViewBoxWidth;
    final box = BrandAssets.symbolBoxInLogoFor(locale);
    symbolEnd = Rect.fromLTWH(
      logo.left + box.left * unit,
      logo.top + box.top * unit,
      box.width * unit,
      box.height * unit,
    );
  }

  final String logoAsset;
  final Rect symbolStart;
  final Rect logo;
  late final Rect symbolEnd;

  /// Centred across, with the logo, divider and tagline together a little
  /// above the middle.
  static Rect _logoRect(Size screen) {
    final width = math.min(_Splash.logoWidth, screen.width - 48);
    final height = width / BrandAssets.logoAspectRatio;
    return Rect.fromLTWH(
      (screen.width - width) / 2,
      screen.height * 0.45 - (height + 120) / 2,
      width,
      height,
    );
  }
}

/// The symbol moving from the native splash's place onto the logo, and the
/// logo fading in over it.
class _Brand extends StatelessWidget {
  const _Brand({
    required this.layout,
    required this.move,
    required this.logo,
    required this.reduceMotion,
  });

  final _Layout layout;
  final Animation<double> move;
  final Animation<double> logo;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Semantics(
      label: t.appTitle,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: Listenable.merge([move, logo]),
        builder: (context, _) {
          final symbol = reduceMotion
              ? layout.symbolStart
              : Rect.lerp(layout.symbolStart, layout.symbolEnd, move.value)!;
          // Without motion the symbol fades out in place; with it, the
          // logo's own symbol lands exactly on it, so it can stay until the
          // logo is opaque.
          final symbolOpacity = reduceMotion ? 1 - logo.value : 1.0;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (logo.value < 1 && symbolOpacity > 0)
                Positioned.fromRect(
                  rect: symbol,
                  child: Opacity(
                    opacity: symbolOpacity,
                    child: BrandPicture(
                      BrandAssets.symbolOnNavy,
                      key: SplashView.symbolKey,
                      width: symbol.width,
                      height: symbol.height,
                    ),
                  ),
                ),
              if (logo.value > 0)
                Positioned.fromRect(
                  rect: layout.logo,
                  child: Opacity(
                    opacity: logo.value,
                    child: BrandPicture(
                      layout.logoAsset,
                      key: SplashView.logoKey,
                      width: layout.logo.width,
                      height: layout.logo.height,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The divider and the tagline under the logo.
class _Tagline extends StatelessWidget {
  const _Tagline();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final tagline = AppTextStyles.headlineMd.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w700,
      height: 1.375,
      shadows: const [
        Shadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 1),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Divider(),
        const SizedBox(height: 20),
        Text(t.splashTagline, textAlign: TextAlign.center, style: tagline),
      ],
    );
  }
}

/// The globe lines and dots, 520 px square at 6 % opacity, centred.
class _Pattern extends StatelessWidget {
  const _Pattern();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: OverflowBox(
        minWidth: 520,
        maxWidth: 520,
        minHeight: 520,
        maxHeight: 520,
        child: Opacity(
          opacity: 0.06,
          child: SvgPicture.asset(
            'assets/images/splash_pattern.svg',
            width: 520,
            height: 520,
          ),
        ),
      ),
    );
  }
}

/// A 288 px teal circle blurred by 96 px, centred at 38 % of the height,
/// pulsing between 35 % and 65 % opacity and 1–1.08 scale.
class _Glow extends StatelessWidget {
  const _Glow({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -0.24), // 38 % from the top.
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            // 0 → 1 → 0 over one cycle, eased like CSS ease-in-out.
            final t = Curves.easeInOut.transform(
              1 - (2 * animation.value - 1).abs(),
            );
            return Opacity(
              opacity: 0.35 + 0.3 * t,
              child: Transform.scale(scale: 1 + 0.08 * t, child: child),
            );
          },
          child: ImageFiltered(
            // CSS blur(96px) is a Gaussian with σ = 96 px; the box leaves
            // 3σ on each side for it.
            imageFilter: ImageFilter.blur(
              sigmaX: 96,
              sigmaY: 96,
              tileMode: TileMode.decal,
            ),
            child: Container(
              width: 288 + 6 * 96,
              height: 288 + 6 * 96,
              alignment: Alignment.center,
              child: Container(
                width: 288,
                height: 288,
                // Full teal: the pulse's opacity replaces the frame's
                // `opacity-20` class.
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _Splash.teal,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 176 px rule with a 6 px dot in the middle, at 60 % opacity. Each line
/// fades out towards the dot, as in the frame.
class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    Widget line(Alignment fadeTo) => Expanded(
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: fadeTo,
            end: -fadeTo,
            colors: const [Color(0x005EEAD4), _Splash.teal300, _Splash.teal400],
          ),
        ),
      ),
    );

    return Opacity(
      opacity: 0.6,
      child: SizedBox(
        width: 176,
        child: Row(
          children: [
            line(Alignment.centerRight),
            const SizedBox(width: 8),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: _Splash.teal400,
              ),
            ),
            const SizedBox(width: 8),
            line(Alignment.centerLeft),
          ],
        ),
      ),
    );
  }
}

/// Three bouncing dots, a 112×2 progress bar and the version.
class _Footer extends StatelessWidget {
  const _Footer({required this.animation, required this.version});

  final Animation<double> animation;
  final String version;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Padding(
      // `pb-2`, plus the taller line box of the frame's version text.
      padding: const EdgeInsets.only(bottom: 11),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: t.loadingLabel,
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // CSS delays: -0.32 s, -0.16 s, 0 of a 1.4 s cycle.
                        _Dot(8, _Splash.teal, _phase(0.32 / 1.4)),
                        const SizedBox(width: 8),
                        _Dot(10, _Splash.teal300, _phase(0.16 / 1.4)),
                        const SizedBox(width: 8),
                        _Dot(8, _Splash.teal, _phase(0)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProgressBar(progress: (animation.value * 2) % 1),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'v$version',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontFamily: AppFonts.latin,
              fontSize: 11,
              height: 16 / 11,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.1,
              color: _Splash.version,
            ),
          ),
        ],
      ),
    );
  }

  /// Where a dot is in its bounce (0–1), shifted by [lead] of a cycle.
  double _phase(double lead) => (animation.value * 3 + lead) % 1;
}

/// One loader dot. CSS `dotBounce`: scale 0.75 and 40 % opacity at the ends
/// of the cycle, 1.15 and 100 % at 40 %, resting from 80 %.
class _Dot extends StatelessWidget {
  const _Dot(this.size, this.color, this.phase);

  final double size;
  final Color color;
  final double phase;

  @override
  Widget build(BuildContext context) {
    final double t;
    if (phase < 0.4) {
      t = Curves.easeInOut.transform(phase / 0.4);
    } else if (phase < 0.8) {
      t = 1 - Curves.easeInOut.transform((phase - 0.4) / 0.4);
    } else {
      t = 0;
    }
    return Opacity(
      opacity: 0.4 + 0.6 * t,
      child: Transform.scale(
        scale: 0.75 + 0.4 * t,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      ),
    );
  }
}

/// CSS `subtleProgress` on a 112×2 track at 10 % white: the fill grows from
/// 12 % to 68 % while sliding right, then fills the track.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress});

  /// 0–1 through one 2 s cycle.
  final double progress;

  static const double width = 112;

  @override
  Widget build(BuildContext context) {
    final p = Curves.easeInOut.transform(progress);
    final double fill;
    final double shift;
    if (p < 0.5) {
      final k = p / 0.5;
      fill = 0.12 + (0.68 - 0.12) * k;
      shift = 0.4 * k;
    } else {
      final k = (p - 0.5) / 0.5;
      fill = 0.68 + (1 - 0.68) * k;
      shift = 0.4 * (1 - k);
    }
    final fillWidth = width * fill;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(1),
        child: Container(
          width: width,
          height: 2,
          color: Colors.white.withValues(alpha: 0.1),
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            // translateX(%) is a share of the fill's own width.
            offset: Offset(math.min(fillWidth * shift, width), 0),
            child: Container(
              width: fillWidth,
              height: 2,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1),
                gradient: const LinearGradient(
                  colors: [_Splash.teal400, _Splash.teal],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
