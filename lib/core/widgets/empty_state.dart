// The empty state (PLAN §3), from Stitch 11.1a: a 96px tinted circle with an
// icon, a title, a subtitle and an optional CTA. The compact card version is
// the 01.1 "no results" block.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// A centred "nothing here" message.
///
/// [action] is usually an [AppButton] (11.1a "تصفّح الباقات"); [links] sit in a
/// row below it (01.1 tab links). The [EmptyState.compact] version is a white
/// bordered card with a smaller grey circle, for empty search results inside
/// a list.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.links = const [],
  }) : compact = false;

  const EmptyState.compact({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.links = const [],
  }) : compact = true;

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  final List<Widget> links;

  /// The 01.1 card version.
  final bool compact;

  /// Diameter of the icon circle.
  static const double circleSize = 96;
  static const double compactCircleSize = 56;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    final circle = Container(
      key: const ValueKey('emptyStateCircle'),
      width: compact ? compactCircleSize : circleSize,
      height: compact ? compactCircleSize : circleSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: compact
            ? colors.surfaceLow
            : colors.secondaryFixed.withValues(alpha: 0.3),
      ),
      child: Icon(
        icon,
        size: compact ? 28 : 44,
        color: compact ? colors.textMuted : colors.secondary,
      ),
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: circle),
        SizedBox(height: compact ? AppSpacing.md - 4 : AppSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style:
                (compact ? AppTextStyles.headlineMd : AppTextStyles.headlineLg)
                    .copyWith(color: colors.textPrimary),
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: compact ? AppSpacing.xs : AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
            ),
          ),
        ],
        if (action != null) ...[
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
          action!,
        ],
        if (links.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            children: links,
          ),
        ],
      ],
    );

    if (!compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenMargin,
          vertical: AppSpacing.xl,
        ),
        child: Center(child: content),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 48,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
      ),
      child: content,
    );
  }
}
