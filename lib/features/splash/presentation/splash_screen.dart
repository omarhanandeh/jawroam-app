// Splash (00), from the Stitch frame "شاشة البداية (داكن)": a navy radial
// gradient with a faint globe pattern and a teal glow, the emblem, the
// bilingual wordmark, a divider, the tagline, then a dot loader, a thin
// progress bar and the app version at the bottom.
//
// It loads `/app-config` and the stored session (checked with `GET /auth/me`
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
    // `load()` never throws: a failed request keeps the defaults and the
    // app continues (PLAN §0.1).
    final (config, _) = await (
      ref.read(remoteAppConfigProvider.notifier).load(),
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
/// tests, which freezes the loader at a fixed frame.
class SplashView extends StatefulWidget {
  const SplashView({super.key, required this.version, this.animate = true});

  /// Shown as "v1.0.0".
  final String version;
  final bool animate;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  /// One 4 s cycle drives everything: the glow pulses once, the dots bounce
  /// (1.4 s in CSS, here 4 s / 3 ≈ 1.33 s) and the bar runs twice (2 s).
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
    // A frame close to the Stitch screenshot when frozen.
    value: 0.3,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: _Splash.navyDeep,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: colors.splashGradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const _Pattern(),
            _Glow(animation: _controller),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 48,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(height: 32),
                    // `-mt-6` in the frame; its Cairo line boxes are taller
                    // than IBM Plex's, so -12 lands the hero where it is
                    // drawn there.
                    Transform.translate(
                      offset: const Offset(0, -12),
                      child: const _Hero(),
                    ),
                    _Footer(animation: _controller, version: widget.version),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colours that only Splash uses (Tailwind teal and slate in the frame).
abstract final class _Splash {
  /// The page behind the gradient (`#07192F`).
  static const Color navyDeep = Color(0xFF07192F);

  /// `#14B8A6`: glow and the outer loader dots.
  static const Color teal = Color(0xFF14B8A6);

  /// Tailwind teal-300: the middle loader dot and the pattern.
  static const Color teal300 = Color(0xFF5EEAD4);

  /// Tailwind teal-400 (`#2DD4BF`): the wordmark dot and the divider.
  static const Color teal400 = Color(0xFF2DD4BF);

  /// Tailwind slate-400 at 70 %: the version.
  static const Color version = Color(0xB394A3B8);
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

/// The emblem, wordmark, divider and tagline.
class _Hero extends StatelessWidget {
  const _Hero();

  static const String emblemAsset = 'assets/images/splash_emblem.svg';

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
        const _Emblem(),
        const SizedBox(height: 20),
        // The brand lockup reads the same in both languages, so it keeps the
        // design's right-to-left order.
        Semantics(
          label: t.appTitle,
          excludeSemantics: true,
          // Scales down rather than overflow on narrow phones or with large
          // text settings.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.brandWordmarkArabic,
                    style: const TextStyle(
                      fontFamily: AppFonts.arabic,
                      fontSize: 36,
                      height: 40 / 36,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    // The "•" of the design: a 30 px black-weight bullet.
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: _Splash.teal400,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    t.brandWordmarkLatin,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontFamily: AppFonts.latin,
                      fontSize: 24,
                      height: 32 / 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _Divider(),
        const SizedBox(height: 20),
        Text(t.splashTagline, textAlign: TextAlign.center, style: tagline),
      ],
    );
  }
}

/// The 112 px emblem with its teal drop shadow (`0 12px 24px` at 30 %).
class _Emblem extends StatelessWidget {
  const _Emblem();

  static const double size = 112;

  @override
  Widget build(BuildContext context) {
    final emblem = SvgPicture.asset(
      _Hero.emblemAsset,
      width: size,
      height: size,
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // CSS drop-shadow follows the drawing's outline: a blurred,
          // tinted copy underneath does the same.
          Positioned.fill(
            top: 12,
            bottom: -12,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 12,
                sigmaY: 12,
                tileMode: TileMode.decal,
              ),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  _Splash.teal.withValues(alpha: 0.3),
                  BlendMode.srcIn,
                ),
                child: emblem,
              ),
            ),
          ),
          emblem,
        ],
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
