// A soft opacity pulse, shared by loading skeletons and the "active" status
// dot (Stitch 11.1.1 `animate-pulse`).

import 'package:flutter/material.dart';

/// Fades [child] between [minOpacity] and full opacity, back and forth.
/// It stays fully visible when the platform asks for reduced motion.
class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    required this.child,
    this.minOpacity = 0.5,
    this.duration = const Duration(milliseconds: 900),
  });

  final Widget child;
  final double minOpacity;

  /// One fade, out or in.
  final Duration duration;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    lowerBound: widget.minOpacity,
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
