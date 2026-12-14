// The app's top bar (PLAN §3), from Stitch 04, 11.1, 11.1.1a and 11.6
// (pushed screens), 10 and 10.2 (frosted) and 11 (tab root).

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// A top bar: 56px, white with a soft shadow, a 48px back button on the
/// start side, a centred 18/700 title with an optional muted subtitle (an
/// order number, shown LTR), and optional [actions] on the end side.
///
/// - The back button shows when the route can pop (or always with
///   [showBack]); its arrow points to the start side in both directions.
/// - [frosted] gives the translucent, blurred bar of the auth screens.
/// - [AppTopBar.tabRoot] is the 64px bar of a tab root (11): no back
///   button and the title on the start side.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
    this.showBack,
    this.onBack,
    this.frosted = false,
  }) : centerTitle = true,
       height = AppSpacing.appBarHeight;

  /// The bar of a tab root, such as حسابي (11).
  const AppTopBar.tabRoot({
    super.key,
    this.title,
    this.actions = const [],
    this.leading,
    this.frosted = false,
  }) : subtitle = null,
       showBack = false,
       onBack = null,
       centerTitle = false,
       height = AppSpacing.appBarHeightProfile;

  /// The title text, already translated.
  final String? title;

  /// A line under the title, such as the order number "#JR-94855". It's
  /// laid out LTR.
  final String? subtitle;

  /// Widgets on the end side, such as the EN pill.
  final List<Widget> actions;

  /// Replaces the back button.
  final Widget? leading;

  /// Forces the back button on or off. By default it shows when the current
  /// route can pop.
  final bool? showBack;

  /// Called by the back button. Defaults to popping the current route.
  final VoidCallback? onBack;

  final bool frosted;
  final bool centerTitle;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    Widget? leadingWidget = leading;
    final back = showBack ?? Navigator.canPop(context);
    if (leadingWidget == null && back) {
      leadingWidget = AppBackButton(onPressed: onBack);
    }

    Widget? middle;
    if (title != null) {
      middle = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centerTitle
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            title!,
            style: AppTextStyles.headlineMd.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              textDirection: TextDirection.ltr,
              style: AppTextStyles.labelMd.copyWith(
                fontWeight: FontWeight.w500,
                color: colors.textMuted,
              ),
              maxLines: 1,
            ),
        ],
      );
    }

    // The 48px back button sits 4px from the edge (Stitch: -mr-3 on a 16px
    // margin); a bar without one keeps the 16px screen margin.
    final startPadding = leadingWidget != null ? AppSpacing.xs : AppSpacing.md;
    // A centred title needs the same inset on both sides (Stitch mirrors
    // the back button with a 48px spacer at -ml-3).
    final endPadding =
        actions.isNotEmpty || (centerTitle && leadingWidget != null)
        ? AppSpacing.xs
        : AppSpacing.md;

    Widget bar = SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: startPadding,
            end: endPadding,
          ),
          child: NavigationToolbar(
            leading: leadingWidget == null
                ? null
                : Center(widthFactor: 1, child: leadingWidget),
            middle: middle,
            // Keeps the title centred when there are no actions.
            trailing: actions.isEmpty
                ? (centerTitle && leadingWidget != null
                      ? const SizedBox(width: AppSpacing.minTouchTarget)
                      : null)
                : Row(mainAxisSize: MainAxisSize.min, children: actions),
            centerMiddle: centerTitle,
            middleSpacing: leadingWidget != null ? AppSpacing.xs : 0,
          ),
        ),
      ),
    );

    bar = DecoratedBox(
      decoration: BoxDecoration(
        color: frosted
            ? colors.surface.withValues(alpha: 0.85)
            : colors.surface,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0A2540), // rgba(10,37,64,.04)
            offset: Offset(0, 1),
            blurRadius: 8,
          ),
        ],
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: colors.textPrimary, size: 24),
        child: bar,
      ),
    );

    if (frosted) {
      bar = ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: bar,
        ),
      );
    }

    return Semantics(container: true, child: bar);
  }
}

/// The 48px round back button. The arrow points to the start side: left in
/// LTR, right in RTL (Stitch uses `arrow_forward` in its RTL frames).
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed});

  /// Defaults to popping the current route.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed ?? () => Navigator.maybePop(context),
      constraints: const BoxConstraints.tightFor(
        width: AppSpacing.minTouchTarget,
        height: AppSpacing.minTouchTarget,
      ),
      padding: EdgeInsets.zero,
      color: AppColors.of(context).textPrimary,
      icon: Transform.flip(
        flipX: rtl,
        child: const Icon(Symbols.arrow_back, size: 24),
      ),
    );
  }
}
