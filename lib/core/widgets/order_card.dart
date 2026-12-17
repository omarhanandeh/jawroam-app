// The order card of My orders / شرائحي (PLAN §3), from Stitch 11.1
// (`7444793e`): a 12px-radius white card with the L1 shadow and a 1px
// border, 16px padding and 8px between rows:
// 1. The 32px flag and the package title (14/600 `primary`, wraps), with the
//    price at the end (14/700 `primary`).
// 2. The order number (LTR) • the order date, muted 12/600.
// 3. The payment method with its 16px icon (12/600 `textBody`), and the
//    status chip at the end.
// 4. Optional actions under a divider, in `secondary` 12/600 (for example
//    "تفاصيل الشريحة" and "كمّل الدفع"). The screen picks them by status.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../features/checkout/domain/order.dart';
import '../../features/checkout/presentation/order_labels.dart';
import '../../features/store/domain/destination.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/formatters.dart';
import 'flag_avatar.dart';
import 'price_text.dart';
import 'status_badge.dart';

/// The flag of an order's destination: the flag image or emoji for a
/// country, `public` for a region and `language` for global plans.
class OrderFlagAvatar extends StatelessWidget {
  const OrderFlagAvatar({
    super.key,
    required this.destination,
    this.size = FlagSize.md,
  });

  final OrderDestination? destination;
  final double size;

  @override
  Widget build(BuildContext context) {
    final type = destination?.type;
    return FlagAvatar(
      url: destination?.flagUrl,
      code: type == DestinationType.country ? destination?.code : null,
      icon: switch (type) {
        DestinationType.country => null,
        DestinationType.global => Symbols.language,
        _ => Symbols.public,
      },
      size: size,
    );
  }
}

/// One order in the orders list (11.1).
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    this.actions = const [],
    this.onTap,
  });

  final Order order;

  /// Shown under a divider, spread across the row. Empty hides the row.
  final List<OrderCardAction> actions;

  /// Opens the order; `null` makes the card itself not tappable.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final title = order.title(locale);
    final price = order.price;
    final created = order.createdAt;
    final muted = AppTextStyles.labelMd.copyWith(color: colors.textMuted);
    final heading = AppTextStyles.labelLg.copyWith(color: colors.primary);

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            OrderFlagAvatar(destination: order.package.destination),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(title, style: heading)),
            const SizedBox(width: AppSpacing.sm),
            if (price != null)
              PriceText(
                price,
                style: heading.copyWith(fontWeight: FontWeight.w700),
              )
            else
              Text(
                t.orderPriceUnknown,
                style: heading.copyWith(fontWeight: FontWeight.w700),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              label: t.orderNumberSemantics(order.orderNumber),
              excludeSemantics: true,
              child: Text(
                '#${order.orderNumber}',
                textDirection: TextDirection.ltr,
                style: muted,
              ),
            ),
            if (created != null) ...[
              ExcludeSemantics(child: Text('•', style: muted)),
              Text(formatDate(created, locale), style: muted),
            ],
          ],
        ),
        // Stitch adds 4px above this row.
        const SizedBox(height: AppSpacing.sm + AppSpacing.xs),
        Row(
          children: [
            Icon(
              orderPaymentMethodIcon(order.paymentMethod),
              size: 16,
              color: colors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                orderPaymentMethodLabel(t, order.paymentMethod),
                style: AppTextStyles.labelMd.copyWith(color: colors.textBody),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            StatusBadge(status: order.status),
          ],
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: AppRadius.rLg,
        clipBehavior: Clip.antiAlias,
        // One node per card, so the sort keys order its own children.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // One node with the tap and the whole summary as its label,
              // read before the card's actions (T-R.4).
              Semantics(
                container: true,
                sortKey: const OrdinalSortKey(0),
                child: MergeSemantics(
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        actions.isEmpty ? AppSpacing.md : AppSpacing.sm,
                      ),
                      child: details,
                    ),
                  ),
                ),
              ),
              if (actions.isNotEmpty)
                Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: colors.border)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: actions,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A text action of [OrderCard]: an optional leading icon, the label, and
/// an optional `arrow_back` (forward in RTL) that flips with the direction.
/// The tap area is 48px high.
class OrderCardAction extends StatelessWidget {
  const OrderCardAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.forwardArrow = true,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool forwardArrow;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = colors.secondary;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
              ],
              Text(label, style: AppTextStyles.labelMd.copyWith(color: color)),
              if (forwardArrow) ...[
                const SizedBox(width: 6),
                // Symbols.arrow_forward has matchTextDirection: it points
                // left in RTL (Stitch's `arrow_back`) and right in LTR.
                Icon(Symbols.arrow_forward, size: 18, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
