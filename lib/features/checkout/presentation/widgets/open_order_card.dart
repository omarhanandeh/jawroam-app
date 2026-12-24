// "عندك طلب CliQ مفتوح اليوم" on checkout (04): CliQ is blocked by the
// one-order-a-day limit, and today's order is still open (API.md §6.1
// `open_order`, §6.2 `cliq_daily_limit`). The button opens that order, with
// its transfer details showing when it still waits for the transfer, so the
// customer isn't left at a disabled CliQ card.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/checkout_options.dart';
import '../../domain/order.dart' show OrderStatus;

class OpenOrderCard extends StatelessWidget {
  const OpenOrderCard({super.key, required this.order});

  final OpenOrderRef order;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final awaiting = order.status != OrderStatus.processing;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.rLg,
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.receipt_long, size: 24, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        t.checkoutOpenOrderTitle,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        awaiting
                            ? t.checkoutOpenOrderAwaiting
                            : t.checkoutOpenOrderProcessing,
                        style: AppTextStyles.bodyMd.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppButton.primary(
              key: const ValueKey('checkoutOpenOrder'),
              label: t.checkoutOpenOrderAction,
              trailingIcon: Symbols.arrow_forward,
              expand: true,
              onPressed: () => context.go(
                AppRoutes.esimDetails(order.orderId, showPayment: awaiting),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
