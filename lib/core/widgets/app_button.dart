// The app's buttons (PLAN §3): 48px high, radius 12, scale to 0.98 while
// pressed, with loading and disabled states.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// The look of an [AppButton].
enum AppButtonVariant {
  /// Navy filled: the main action of a screen.
  primary,

  /// White with a 1.5px navy border and navy text (06 "متابعة الطلب").
  secondary,

  /// No background, `secondary` (teal) text: links and minor actions.
  text,

  /// Light red tint (`errorContainer` at 40%) with red text: log out,
  /// delete (11 "تسجيل الخروج").
  danger,

  /// WhatsApp green with white text (11.6 "ابدأ المحادثة").
  whatsapp,

  /// Compact teal outline: 40px high, 1px `secondary` border and text,
  /// 14/500 label, 16px icons (11 "تعديل الحساب"). Only for secondary
  /// actions inside cards; full-size actions use [secondary].
  accentOutline,

  /// Compact navy outline: 40px high, 1px `primary` border and text, 14/600
  /// label, 18px icons (11.1.1b "حفظ الصورة"). Sized to its label.
  secondaryCompact,
}

/// A button from the design system.
///
/// [onPressed] `null` disables it: `surfaceHigh` background and muted text.
/// While [loading], it shows a spinner and [loadingLabel] (default
/// "جاري الإرسال..." / "Sending…") and ignores taps.
///
/// [leadingIcon] sits on the start side and [trailingIcon] on the end side,
/// so they swap sides in RTL. Set [mirrorIconsInRtl] for directional icons
/// (arrows, chevrons) so their glyphs also point the other way in RTL.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.text;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.danger;

  /// See [AppButtonVariant.accentOutline]. Visually 40px high.
  const AppButton.accentOutline({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.accentOutline;

  /// See [AppButtonVariant.secondaryCompact]. Visually 40px high.
  const AppButton.secondaryCompact({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.secondaryCompact;

  const AppButton.whatsapp({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.mirrorIconsInRtl = false,
    this.loading = false,
    this.loadingLabel,
    this.expand = false,
  }) : variant = AppButtonVariant.whatsapp;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  /// Mirror the icon glyphs in RTL (for arrows and chevrons).
  final bool mirrorIconsInRtl;

  final bool loading;

  /// Text next to the spinner while [loading].
  final String? loadingLabel;

  /// Fill the available width. Leave `false` inside a `Row` unless the
  /// button is wrapped in `Expanded`.
  final bool expand;

  /// The scale while pressed.
  static const double pressedScale = 0.98;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(AppButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = _ButtonStyle.of(widget.variant, colors);
    final disabled = widget.onPressed == null && !widget.loading;
    final background = disabled
        ? (widget.variant == AppButtonVariant.text
              ? Colors.transparent
              : colors.surfaceHigh)
        : style.background;
    final foreground = disabled ? colors.textMuted : style.foreground;
    final border = disabled || style.border == null
        ? null
        : BorderSide(color: style.border!, width: style.borderWidth);
    final textStyle = AppTextStyles.labelLg.copyWith(
      color: foreground,
      fontWeight: style.fontWeight,
    );

    final Widget content;
    if (widget.loading) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              widget.loadingLabel ??
                  AppLocalizations.of(context)!.buttonLoading,
              style: textStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    } else {
      final leading = widget.leadingIcon != null
          ? _icon(widget.leadingIcon!, foreground, style.iconSize)
          : null;
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: AppSpacing.sm),
          ],
          Flexible(
            child: Text(
              widget.label,
              style: textStyle,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (widget.trailingIcon != null) ...[
            const SizedBox(width: AppSpacing.sm),
            _icon(widget.trailingIcon!, foreground, style.iconSize),
          ],
        ],
      );
    }

    final shape = RoundedRectangleBorder(
      borderRadius: AppRadius.rLg,
      side: border ?? BorderSide.none,
    );

    Widget button = Material(
      color: background,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _enabled ? widget.onPressed : null,
        onHighlightChanged: _enabled ? _setPressed : null,
        splashColor: foreground.withValues(alpha: 0.12),
        highlightColor: foreground.withValues(alpha: 0.06),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: style.height,
            minWidth: style.height,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: style.horizontalPadding),
            child: Center(widthFactor: 1, child: content),
          ),
        ),
      ),
    );

    if (widget.expand) {
      button = SizedBox(width: double.infinity, child: button);
    }

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.loading ? null : widget.label,
      excludeSemantics: !widget.loading,
      // Buttons drawn smaller than 48px (the compact outlines) still get a 48×48
      // tap target, like MaterialTapTargetSize.padded.
      child: _TapTargetPadding(
        minSize: const Size.square(AppSpacing.minTouchTarget),
        child: AnimatedScale(
          scale: _pressed ? AppButton.pressedScale : 1,
          duration: const Duration(milliseconds: 100),
          child: SizedBox(height: style.height, child: button),
        ),
      ),
    );
  }

  Widget _icon(IconData icon, Color color, double size) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final glyph = Icon(icon, size: size, color: color);
    // Icons with matchTextDirection (the Material Symbols arrows) already
    // mirror themselves; flipping them again would point them backwards.
    if (widget.mirrorIconsInRtl && rtl && !icon.matchTextDirection) {
      return Transform.flip(flipX: true, child: glyph);
    }
    return glyph;
  }
}

class _ButtonStyle {
  const _ButtonStyle(this.background, this.foreground, [this.border])
    : borderWidth = 1.5,
      height = AppSpacing.minTouchTarget,
      fontWeight = FontWeight.w600,
      iconSize = 20,
      horizontalPadding = AppSpacing.md;

  const _ButtonStyle.compact(
    this.background,
    this.foreground,
    this.border, {
    this.fontWeight = FontWeight.w500,
    this.iconSize = 16,
    this.horizontalPadding = AppSpacing.lg,
  }) : borderWidth = 1,
       height = 40;

  factory _ButtonStyle.of(AppButtonVariant variant, AppColors c) {
    return switch (variant) {
      AppButtonVariant.primary => _ButtonStyle(c.primary, Colors.white),
      AppButtonVariant.secondary => _ButtonStyle(
        c.surface,
        c.primary,
        c.primary,
      ),
      AppButtonVariant.text => _ButtonStyle(Colors.transparent, c.secondary),
      AppButtonVariant.danger => _ButtonStyle(
        c.errorContainer.withValues(alpha: 0.4),
        c.error,
      ),
      AppButtonVariant.whatsapp => _ButtonStyle(c.whatsapp, Colors.white),
      AppButtonVariant.accentOutline => _ButtonStyle.compact(
        Colors.transparent,
        c.secondary,
        c.secondary,
      ),
      AppButtonVariant.secondaryCompact => _ButtonStyle.compact(
        c.surface,
        c.primary,
        c.primary,
        fontWeight: FontWeight.w600,
        iconSize: 18,
        horizontalPadding: AppSpacing.md,
      ),
    };
  }

  final Color background;
  final Color foreground;
  final Color? border;
  final double borderWidth;
  final double height;
  final FontWeight fontWeight;
  final double iconSize;
  final double horizontalPadding;
}

/// Lays [child] out at its own size, centred in a box of at least [minSize],
/// and sends taps anywhere in that box to the child's centre. The same idea
/// as Material's padded tap target, which is private to the framework.
class _TapTargetPadding extends SingleChildRenderObjectWidget {
  const _TapTargetPadding({required this.minSize, required super.child});

  final Size minSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTapTargetPadding(minSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTapTargetPadding renderObject,
  ) {
    renderObject.minSize = minSize;
  }
}

class _RenderTapTargetPadding extends RenderShiftedBox {
  _RenderTapTargetPadding(this._minSize) : super(null);

  Size _minSize;
  Size get minSize => _minSize;
  set minSize(Size value) {
    if (_minSize == value) return;
    _minSize = value;
    markNeedsLayout();
  }

  Size _sizeFor(Size childSize, BoxConstraints constraints) {
    return constraints.constrain(
      Size(
        math.max(childSize.width, minSize.width),
        math.max(childSize.height, minSize.height),
      ),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.constrain(Size.zero);
    return _sizeFor(child.getDryLayout(constraints.loosen()), constraints);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size.zero);
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeFor(child.size, constraints);
    final parentData = child.parentData! as BoxParentData;
    parentData.offset = Alignment.center.alongOffset(
      size - child.size as Offset,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final child = this.child;
    if (child == null || !size.contains(position)) return false;
    final center = child.size.center(Offset.zero);
    return result.addWithRawTransform(
      transform: MatrixUtils.forceToPoint(center),
      position: center,
      hitTest: (result, position) => child.hitTest(result, position: center),
    );
  }
}
