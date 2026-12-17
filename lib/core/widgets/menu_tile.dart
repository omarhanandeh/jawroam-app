// A row of the Profile menu (11), from Stitch `84d0db7f`: at least 52px
// high, 16px side padding, a 20px `secondary` icon, a 14/500 `primary`
// label, an optional muted value or red count badge, and an 18px muted
// chevron that points to the end side.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';

class MenuTile extends StatelessWidget {
  const MenuTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.badgeCount,
  });

  /// The minimum row height.
  static const double minHeight = 52;

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// A muted value before the chevron, such as the current language.
  final String? value;

  /// A red count pill before the chevron; hidden when `null` or 0.
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final count = badgeCount ?? 0;
    return Semantics(
      button: true,
      value: [?value, if (count > 0) '$count'].join(', '),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: colors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ExcludeSemantics(
                    child: Text(
                      value!,
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
                if (count > 0) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ExcludeSemantics(child: _CountBadge(count: count)),
                ],
                const SizedBox(width: AppSpacing.xs),
                // Mirrors itself in RTL (`matchTextDirection`), so it
                // points to the end side: `chevron_left` in the RTL frame.
                Icon(Symbols.chevron_right, size: 18, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The red pill: at least 20×20, 11/700 white, Western digits.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.error,
        borderRadius: AppRadius.rFull,
      ),
      child: Text(
        ltrIsolate(count > 99 ? '99+' : '$count'),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          height: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
