// The order status chip (PLAN §3), from Stitch 11.1 and 11.1.1: a pill with
// a 12px label on a tinted background; `active` adds a pulsing green dot.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../models/order_status.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'pulse.dart';

/// One API order status (API.md §2.4), each with its own colours and label.
///
/// [label] replaces the default text where a screen words it differently,
/// for example "بانتظار التأكيد" on 06 for an `awaiting_payment` order.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.label});

  final OrderStatus status;
  final String? label;

  /// Background and text colours for [status].
  static ({Color background, Color foreground}) colorsFor(
    AppColors c,
    OrderStatus status,
  ) => switch (status) {
    OrderStatus.awaitingPayment => (
      background: c.warningSurface,
      foreground: c.warningText,
    ),
    OrderStatus.processing => (
      background: c.surfaceContainer,
      foreground: c.primary,
    ),
    OrderStatus.ready => (background: c.cyanTint, foreground: c.secondary),
    OrderStatus.active => (
      background: c.successSurface,
      foreground: c.successText,
    ),
    OrderStatus.expired => (
      background: c.expiredSurface,
      foreground: c.expired,
    ),
    OrderStatus.cancelled => (
      background: c.surfaceHigh,
      foreground: c.textBody,
    ),
    OrderStatus.failed => (background: c.errorContainer, foreground: c.error),
  };

  /// The default label for [status].
  static String labelFor(AppLocalizations t, OrderStatus status) =>
      switch (status) {
        OrderStatus.awaitingPayment => t.orderStatusAwaitingPayment,
        OrderStatus.processing => t.orderStatusProcessing,
        OrderStatus.ready => t.orderStatusReady,
        OrderStatus.active => t.orderStatusActive,
        OrderStatus.expired => t.orderStatusExpired,
        OrderStatus.cancelled => t.orderStatusCancelled,
        OrderStatus.failed => t.orderStatusFailed,
      };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final colors = colorsFor(c, status);
    final text = label ?? labelFor(AppLocalizations.of(context)!, status);

    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: AppRadius.rFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == OrderStatus.active) ...[
              Pulse(
                child: Container(
                  key: const ValueKey('statusDot'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.success,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            // Flexible: at large text sizes a long label wraps instead of
            // overflowing a narrow card (T-R.4).
            Flexible(
              child: Text(
                text,
                style: AppTextStyles.labelMd.copyWith(color: colors.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
