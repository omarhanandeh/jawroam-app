// The translucent pills on the hero strip of 02 and 03 (PLAN §3
// `GlassChip`): "تبدأ عند أول استخدام" with a green dot, "4G/5G".

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// A white-on-glass pill for dark backgrounds such as the [HeroStrip].
///
/// Stitch 02 / 03: 10px side padding, 2px top and bottom, white at 15%,
/// 11/500 white text, and an optional 6px dot before the label.
class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.label, this.dot, this.ltr = false});

  final String label;

  /// The colour of the dot before the label, or `null` for none.
  final Color? dot;

  /// Lays the label out left-to-right, for values such as "4G/5G".
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.15),
        borderRadius: AppRadius.rFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            maxLines: 1,
            textDirection: ltr ? TextDirection.ltr : null,
            style: TextStyle(
              fontSize: 11,
              height: 16 / 11,
              fontWeight: FontWeight.w500,
              color: colors.surface,
            ),
          ),
        ],
      ),
    );
  }
}
