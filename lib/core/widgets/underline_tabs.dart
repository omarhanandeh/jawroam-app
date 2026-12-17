// Underline tabs (PLAN §3 `UnderlineTabs`; Stitch 01, 01.1, 02, 03): the
// Countries / Regions / Global tabs on the Store, and Data / Unlimited on the
// package pages.
//
// Equal-width tabs, 48px high (the frames draw 44; 48 is the minimum
// touch target, T-R.4), on a 1px `border` line. The active tab has a
// bold `primary` label and a 3px `secondary` underline that slides to it;
// the others have muted semibold labels. The frames disagree on the details
// (PLAN §1.3 "Stitch inconsistencies"): this follows 01 and 02, with the
// underline in secondary (§0 #5).
//
// The widget is controlled: the parent keeps [UnderlineTabs.selected] and
// changes it in [UnderlineTabs.onChanged].

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

class UnderlineTabs extends StatelessWidget {
  const UnderlineTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  }) : assert(labels.length > 0),
       assert(selected >= 0 && selected < labels.length);

  /// The tab labels, already translated, in reading order.
  final List<String> labels;

  /// The index of the active tab.
  final int selected;

  /// Called with the index of a tapped tab that isn't active.
  final ValueChanged<int> onChanged;

  static const double height = AppSpacing.minTouchTarget;
  static const double indicatorHeight = 3;
  static const Duration _slide = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final count = labels.length;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          // The 1px line under every tab.
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: ColoredBox(
              color: colors.border,
              child: const SizedBox(height: 1),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: _Tab(
                    label: labels[i],
                    active: i == selected,
                    onTap: i == selected ? null : () => onChanged(i),
                  ),
                ),
            ],
          ),
          // The underline, under the active tab; it slides on a change.
          AnimatedAlign(
            duration: reduceMotion ? Duration.zero : _slide,
            curve: Curves.easeOutCubic,
            alignment: AlignmentDirectional(
              count == 1 ? 0 : -1 + 2 * selected / (count - 1),
              1,
            ),
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              child: ColoredBox(
                color: colors.secondary,
                child: const SizedBox(height: indicatorHeight),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      selected: active,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          // Keeps the label clear of the underline.
          padding: const EdgeInsets.only(
            bottom: UnderlineTabs.indicatorHeight,
            left: 4,
            right: 4,
          ),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 150),
              // It replaces the inherited style, so merge with it to keep
              // the theme's font.
              style: DefaultTextStyle.of(context).style.merge(
                AppTextStyles.labelLg.copyWith(
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active ? colors.primary : colors.textMuted,
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
