// Loading placeholders (PLAN §3): a pulsing grey box, plus row and card
// shapes that match `DestinationRow` (01, 01.1) and `OrderCard` (11.1).
// Stitch has no loading frames, so the shapes copy the loaded layouts.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// A grey block that pulses while content loads. Pulsing stops when the
/// platform asks for reduced motion.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppRadius.rMd,
  }) : circle = false;

  /// A circle of [size], for flags and avatars.
  const Skeleton.circle({super.key, required double size})
    : width = size,
      height = size,
      borderRadius = AppRadius.rFull,
      circle = true;

  final double? width;
  final double height;
  final BorderRadius borderRadius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return _Pulse(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.of(context).surfaceContainer,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : borderRadius,
        ),
      ),
    );
  }
}

/// The shape of a 64px destination row: flag circle, two text lines and a
/// price at the end, in a white bordered row with radius 12.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key});

  static const double height = 64;

  @override
  Widget build(BuildContext context) {
    return _SkeletonSurface(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: const Row(
        children: [
          Skeleton.circle(size: 32),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 96, height: 14),
                SizedBox(height: 6),
                Skeleton(width: 56, height: 10),
              ],
            ),
          ),
          Skeleton(width: 56, height: 14),
        ],
      ),
    );
  }
}

/// The shape of an order card: header (flag, title, price), meta line and a
/// footer with a status pill.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SkeletonSurface(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Skeleton.circle(size: 32),
              SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Skeleton(width: 140, height: 16),
                ),
              ),
              Skeleton(width: 56, height: 16),
            ],
          ),
          SizedBox(height: 14),
          Skeleton(width: 180, height: 12),
          SizedBox(height: 14),
          Row(
            children: [
              Skeleton(width: 96, height: 24, borderRadius: AppRadius.rFull),
              Spacer(),
              Skeleton(width: 72, height: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// A list of [count] skeletons, announced once as "Loading".
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 6,
    this.card = false,
    this.padding = const EdgeInsets.all(AppSpacing.screenMargin),
  });

  final int count;

  /// [SkeletonCard]s instead of [SkeletonRow]s.
  final bool card;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context)!.loadingLabel,
      liveRegion: true,
      excludeSemantics: true,
      child: ListView.separated(
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, _) =>
            SizedBox(height: card ? AppSpacing.gutter : AppSpacing.sm),
        itemBuilder: (_, _) =>
            card ? const SkeletonCard() : const SkeletonRow(),
      ),
    );
  }
}

class _SkeletonSurface extends StatelessWidget {
  const _SkeletonSurface({
    required this.child,
    required this.padding,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
      ),
      child: child,
    );
  }
}

/// Fades its child between 50% and 100% opacity.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});

  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.5,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _controller, child: widget.child);
}
