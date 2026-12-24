// Scrolling a form to the field that stopped it.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Scrolls the widget of [key] into view, near the top of its scroll view,
/// unless it's whole on screen already. It waits for the next frame, when
/// the error lines a refused tap adds are in place. Used when a form's
/// button is tapped with a field missing or wrong, for the first such
/// field.
void revealProblem(GlobalKey key) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = key.currentContext;
    if (context == null || !context.mounted) return;
    final box = context.findRenderObject();
    final position = Scrollable.maybeOf(context)?.position;
    if (box == null || position == null) return;
    // Already whole on screen: the page stays where it is.
    final viewport = RenderAbstractViewport.of(box);
    final top = viewport.getOffsetToReveal(box, 0).offset;
    final bottom = viewport.getOffsetToReveal(box, 1).offset;
    if (position.pixels <= top && position.pixels >= bottom) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  });
  WidgetsBinding.instance.ensureVisualUpdate();
}
