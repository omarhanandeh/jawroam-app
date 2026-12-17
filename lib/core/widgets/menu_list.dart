// The Profile menu card (11), from Stitch `84d0db7f`: white, radius 16,
// 4px padding, a soft shadow, and a 1px `border` line between rows.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_tokens.dart';

/// A card of [MenuTile]s (or any rows) with dividers between them.
class MenuList extends StatelessWidget {
  const MenuList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rXl,
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Material(
          type: MaterialType.transparency,
          clipBehavior: Clip.antiAlias,
          borderRadius: AppRadius.rLg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: colors.border),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
