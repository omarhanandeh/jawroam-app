// One choice pill: the duration filter of 02 and 03 (`DurationChips`) and
// the brand picker on the install-steps page.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// A selectable pill, one of a group where only one is selected.
///
/// Stitch 02: 36px pill, 14px side padding, label 13/600 and optional
/// [count] 12/500. Unselected: white with a 1px `border`, `primary` label,
/// muted count. Selected: `primary` filled, white label, count white 75%.
/// It takes a 48px-high tap area (PLAN §2.3). When its width is bounded,
/// a label too long for it ends with an ellipsis.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.semanticsLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Shown after [label] as `(count)`; nothing when `null`.
  final int? count;

  /// Read instead of [label] (and [count]) by screen readers.
  final String? semanticsLabel;

  /// The pill's height.
  static const double height = 36;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fg = selected ? colors.surface : colors.primary;
    final count = this.count;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: AppSpacing.minTouchTarget,
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? colors.primary : colors.surface,
                borderRadius: AppRadius.rFull,
                border: Border.all(
                  color: selected ? colors.primary : colors.border,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final text = Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  );
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // In a scrolling row the pill is as wide as its label;
                      // where its width is bounded (a Wrap), a long label ends
                      // with an ellipsis instead of overflowing.
                      if (constraints.hasBoundedWidth)
                        Flexible(child: text)
                      else
                        text,
                      if (count != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '($count)',
                          textDirection: TextDirection.ltr,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            height: 16 / 12,
                            fontWeight: FontWeight.w500,
                            color: selected
                                ? colors.surface.withValues(alpha: 0.75)
                                : colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
