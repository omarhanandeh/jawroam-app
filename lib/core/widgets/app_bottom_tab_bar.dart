// The bottom tab bar (PLAN §3), from Stitch 11, 11.1 and 11.6: 64px plus the
// safe area, white with an upward shadow, 22px icons over 10px labels. The
// active tab is teal (`secondary`), bold, with a filled icon and a 16×4 pill
// under its label.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// One tab of an [AppBottomTabBar].
class AppTabItem {
  const AppTabItem({required this.icon, required this.label});

  /// A Material Symbols icon; drawn filled when the tab is active.
  final IconData icon;

  /// The label, already translated.
  final String label;
}

class AppBottomTabBar extends StatelessWidget {
  const AppBottomTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<AppTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// The size of the active tab's indicator pill.
  static const Size indicatorSize = Size(16, 4);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2540), // rgba(10,37,64,.06)
            offset: Offset(0, -2),
            blurRadius: 12,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppSpacing.tabBarHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});

  final AppTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = selected ? colors.secondary : colors.textMuted;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(item.icon, size: 22, color: color, fill: selected ? 1 : 0),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: AppTextStyles.labelSm.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Container(
              key: selected ? const ValueKey('activeTabIndicator') : null,
              width: AppBottomTabBar.indicatorSize.width,
              height: AppBottomTabBar.indicatorSize.height,
              decoration: BoxDecoration(
                color: selected ? colors.secondary : Colors.transparent,
                borderRadius: AppRadius.rFull,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
