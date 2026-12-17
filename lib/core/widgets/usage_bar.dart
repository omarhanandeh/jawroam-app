// The data usage bar of 11.1.1c (PLAN §3 `UsageBar`), from Stitch
// `a1d83566`: an 8px rounded track in `border` with the navy → accent fill
// from the start side, then "مستخدم 2.1 GB من 5 GB" (muted 12/600) at the
// start and "متبقي 2.9 GB" (12/700 `primary`) at the end, and "آخر تحديث:
// قبل 10 دقائق" (muted 12/600) under them.
//
// Three states, from `esim.usage` (API.md §2.4):
// - data: the bar, used of total, and left;
// - unlimited: no bar, "مستخدم X" and the "unlimited" label, no total;
// - no reading yet (`usage: null`): an empty track and "usage not available
//   yet".

import 'package:flutter/material.dart';

import '../../features/checkout/domain/order.dart' show EsimUsage;
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import '../utils/formatters.dart';

class UsageBar extends StatelessWidget {
  const UsageBar({super.key, required this.usage, this.now});

  /// `null` until the first reading.
  final EsimUsage? usage;

  /// The clock for "last updated"; the current time when `null`.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final muted = AppTextStyles.labelMd.copyWith(color: colors.textMuted);
    final strong = AppTextStyles.labelMd.copyWith(
      color: colors.primary,
      fontWeight: FontWeight.w700,
    );
    final usage = this.usage;

    if (usage == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Track(fraction: 0),
          const SizedBox(height: 6),
          Text(t.usageUnavailable, style: muted),
        ],
      );
    }

    final used = ltrIsolate(formatBytes(usage.usedBytes));
    final total = usage.totalBytes;
    final fraction = usage.usedFraction;
    final remaining =
        usage.remainingBytes ??
        (total == null ? null : (total - usage.usedBytes).clamp(0, total));
    final updatedAt = usage.updatedAt;

    final String start;
    final String? end;
    if (usage.unlimited || total == null) {
      start = t.usageUsed(used);
      end = usage.unlimited ? t.dataUnlimited : null;
    } else {
      start = t.usageUsedOf(used, ltrIsolate(formatBytes(total)));
      end = remaining == null
          ? null
          : t.usageLeft(ltrIsolate(formatBytes(remaining)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fraction != null) ...[
          _Track(fraction: fraction),
          const SizedBox(height: 6),
        ],
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(start, style: muted)),
              if (end != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(end, style: strong),
              ],
            ],
          ),
        ),
        if (updatedAt != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            t.usageLastUpdated(formatTimeAgo(updatedAt, locale, now: now)),
            style: muted,
          ),
        ],
      ],
    );
  }
}

/// The 8px track with the gradient fill from the start side.
class _Track extends StatelessWidget {
  const _Track({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppRadius.rFull,
        child: Container(
          key: const ValueKey('usageTrack'),
          height: 8,
          color: colors.border,
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            key: const ValueKey('usageFill'),
            widthFactor: fraction,
            heightFactor: 1,
            child: fraction <= 0
                ? null
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: colors.usageGradient,
                      borderRadius: AppRadius.rFull,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
