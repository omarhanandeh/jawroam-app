// The small grey tags on light cards (PLAN §3 `InfoChip`): "5 GB" and
// "15 يوم" under the destination name on the order cards and details
// (Stitch 11.1.1).

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// A `surfaceLow` tag with a 12/600 muted label and an optional icon.
///
/// Stitch 11.1.1: 8px side padding, 2px top and bottom. The corners use the
/// chip radius `rMd` (PLAN §2.4).
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.label, this.icon, this.ltr = false});

  final String label;

  /// A 14px icon before the label.
  final IconData? icon;

  /// Lays the label out left-to-right, for GB values and other numbers
  /// (PLAN §2.2).
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadius.rMd,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: colors.textMuted),
            const SizedBox(width: AppSpacing.xs),
          ],
          // Flexible: with large text a long label wraps to a second line
          // instead of overflowing its row (T-R.4).
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: ltr ? TextDirection.ltr : null,
              style: AppTextStyles.labelMd.copyWith(color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
