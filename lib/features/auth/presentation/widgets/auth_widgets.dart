// Pieces shared by the auth screens (10, 10.1, 10.2, 10.3), from the Stitch
// login and sign-up frames: the white form card, the header glows, the logo,
// the text link and the notice at the top of a card.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/brand/brand_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';

/// The white card: radius 12, 20px padding, a 1px border and a soft
/// shadow; its children 16px apart.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// The two blurred circles behind the header: `secondaryFixed` at 30 % on
/// the start side, and a pale blue at 40 % lower on the end side.
class AuthGlows extends StatelessWidget {
  const AuthGlows({super.key});

  static const Color _primaryFixed = Color(0xFFD5E3FF);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget glow(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
    return IgnorePointer(
      child: Stack(
        children: [
          PositionedDirectional(
            top: -40,
            start: -60,
            child: glow(300, colors.secondaryFixed.withValues(alpha: 0.3)),
          ),
          PositionedDirectional(
            top: 110,
            end: -60,
            child: glow(260, _primaryFixed.withValues(alpha: 0.5)),
          ),
        ],
      ),
    );
  }
}

/// The brand symbol ([BrandAssets.symbolOnNavy]) on an 80px navy tile.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Center(
      child: Semantics(
        label: t.appTitle,
        image: true,
        excludeSemantics: true,
        child: Container(
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: AppPalette.navyGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppShadows.of(context).l2,
          ),
          child: SvgPicture.asset(
            BrandAssets.symbolOnNavy,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

/// A `secondary` 14/600 text link with a 48px tap height.
class AuthLink extends StatelessWidget {
  const AuthLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              label,
              style: AppTextStyles.labelLg.copyWith(color: colors.secondary),
            ),
          ),
        ),
      ),
    );
  }
}

/// A notice at the top of the card: an icon and text on a tinted surface,
/// and under the text a compact button when there's an [onAction].
class AuthNotice extends StatelessWidget {
  const AuthNotice._(
    this.text,
    this.kind, {
    super.key,
    this.actionLabel,
    this.onAction,
  });

  const AuthNotice.info(String text, {Key? key})
    : this._(text, AuthNoticeKind.info, key: key);
  const AuthNotice.warning(String text, {Key? key})
    : this._(text, AuthNoticeKind.warning, key: key);
  const AuthNotice.error(
    String text, {
    Key? key,
    String? actionLabel,
    VoidCallback? onAction,
  }) : this._(
         text,
         AuthNoticeKind.error,
         key: key,
         actionLabel: actionLabel,
         onAction: onAction,
       );

  final String text;
  final AuthNoticeKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (Color surface, Color color, IconData icon) = switch (kind) {
      AuthNoticeKind.info => (colors.cyanTint, colors.secondary, Symbols.info),
      AuthNoticeKind.warning => (
        colors.warningSurface,
        colors.warningText,
        Symbols.schedule,
      ),
      AuthNoticeKind.error => (
        colors.errorContainer,
        colors.error,
        Symbols.error,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: surface, borderRadius: AppRadius.rLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: kind == AuthNoticeKind.error
                          ? colors.textPrimary
                          : color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: AppSpacing.xs),
            // Its own node, so it isn't read as part of the message.
            Semantics(
              container: true,
              child: AppButton.secondaryCompact(
                label: actionLabel!,
                expand: true,
                onPressed: onAction,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum AuthNoticeKind { info, warning, error }
