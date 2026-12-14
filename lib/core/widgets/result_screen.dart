// The result screen (PLAN §3), from Stitch 06 (pending) and 06a (success):
// no app bar, a close button at the top end, an 80px coloured hero circle
// with a soft glow, a 28px title, a muted subtitle, an optional chip under
// it, then cards and actions.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// The colour of the hero circle.
enum ResultTone {
  /// Amber clock: order received, awaiting confirmation (06).
  pending,

  /// Green check: paid (06a).
  success,

  /// Red cross: payment failed or order cancelled.
  failure,
}

/// A full screen for the outcome of a payment or order.
///
/// [badge] sits under the subtitle (the WhatsApp phone chip on 06 and 06a).
/// [children] are the cards below the hero (order card, install card), 20px
/// apart. [footer] goes at the bottom ("رجوع للمتجر"). The close button only
/// shows when [onClose] is set.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.tone,
    required this.title,
    this.subtitle,
    this.icon,
    this.badge,
    this.children = const [],
    this.footer,
    this.onClose,
  });

  final ResultTone tone;
  final String title;
  final String? subtitle;

  /// Replaces the tone's default icon (`schedule`, `check`, `close`).
  final IconData? icon;
  final Widget? badge;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onClose;

  static const double heroSize = 80;

  /// The hero circle's colour for [tone].
  static Color toneColor(AppColors colors, ResultTone tone) => switch (tone) {
    ResultTone.pending => colors.warning,
    ResultTone.success => colors.success,
    ResultTone.failure => colors.error,
  };

  static IconData _defaultIcon(ResultTone tone) => switch (tone) {
    ResultTone.pending => Symbols.schedule,
    ResultTone.success => Symbols.check,
    ResultTone.failure => Symbols.close,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = toneColor(colors, tone);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: AppSpacing.appBarHeight,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: onClose == null
                      ? null
                      : IconButton(
                          onPressed: onClose,
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          iconSize: 24,
                          color: colors.textPrimary,
                          constraints: const BoxConstraints.tightFor(
                            width: AppSpacing.minTouchTarget,
                            height: AppSpacing.minTouchTarget,
                          ),
                          icon: const Icon(Symbols.close),
                        ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.sm,
                  AppSpacing.screenMargin,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        key: const ValueKey('resultHero'),
                        width: heroSize,
                        height: heroSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.35),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: Icon(
                          icon ?? _defaultIcon(tone),
                          size: 40,
                          weight: 600,
                          color: colors.surface,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.headlineXl.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: Text(
                            subtitle!,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (badge != null) ...[
                      const SizedBox(height: 12),
                      Center(child: badge),
                    ],
                    for (final child in children) ...[
                      const SizedBox(height: AppSpacing.lg),
                      child,
                    ],
                    if (footer != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      Center(child: footer),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
