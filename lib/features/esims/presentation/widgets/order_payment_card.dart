// The payment card of Order details, shared by 11.1.1a, b and c (Stitch
// `0039c240` and `a1d83566`): a white card (radius 12, 1px border, L1
// shadow, 16px padding, 12px between rows) with 14/400 muted labels at the
// start and 14/600 `textPrimary` values at the end:
// - "طريقة الدفع" (payment method);
// - "رقم المرجع" (CliQ reference) as an inline `CopyRow`, for CliQ orders;
// - "سعر الباقة" (package price): `discount.original`, or `price` without a
//   discount;
// - the package, coupon and payment discounts, each only when above 0, in
//   green with a minus; the coupon line carries the `coupon_code` chip
//   (`secondaryFixed` at 40%, `secondary` 12/600, LTR), as in 11.1.1c;
// - a divider and "الإجمالي" (total, 14/700) with `price` (18/700).
//
// The app shows the API's amounts and never computes them (API.md §2.4). A
// legacy order without a price shows "—".

import 'package:flutter/material.dart';

import '../../../../core/models/money.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/copy_row.dart';
import '../../../../core/widgets/price_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/domain/order.dart';
import '../../../checkout/presentation/order_labels.dart';
import '../../../checkout/presentation/widgets/checkout_sections.dart'
    show CheckoutCard;

class OrderPaymentCard extends StatelessWidget {
  const OrderPaymentCard({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final label = AppTextStyles.bodyMd.copyWith(color: colors.textMuted);
    final value = AppTextStyles.labelLg.copyWith(color: colors.textPrimary);
    final discount = order.discount;
    final original = order.originalPrice;
    final cliq = order.cliq;

    Widget row(Widget start, Widget end) => Row(
      children: [
        Expanded(child: start),
        const SizedBox(width: AppSpacing.sm),
        end,
      ],
    );
    Widget amount(Money? money, TextStyle style, {bool minus = false}) =>
        money == null
        ? Text(t.orderPriceUnknown, style: style)
        : PriceText(money, negative: minus, style: style);
    Widget discountLine(String text, Money money, {String? code}) => row(
      Row(
        children: [
          Flexible(child: Text(text, style: label)),
          if (code != null) ...[
            const SizedBox(width: AppSpacing.sm),
            _CouponChip(code: code),
          ],
        ],
      ),
      amount(money, value.copyWith(color: colors.successText), minus: true),
    );
    final total = AppTextStyles.headlineMd.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w700,
    );

    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          row(
            Text(t.orderMethodRowLabel, style: label),
            Text(orderPaymentMethodLabel(t, order.paymentMethod), style: value),
          ),
          if (cliq != null)
            CopyRow.inline(label: t.cliqReferenceLabel, value: cliq.paymentRef),
          row(
            Text(t.checkoutPackagePrice, style: label),
            amount(original, value),
          ),
          if (discount != null) ...[
            if (discount.packageDiscount.isPositive)
              discountLine(t.checkoutPackageDiscount, discount.packageDiscount),
            if (discount.couponDiscount.isPositive)
              discountLine(
                t.checkoutCouponDiscount,
                discount.couponDiscount,
                code: discount.couponCode,
              ),
            if (discount.paymentDiscount.isPositive)
              discountLine(t.checkoutPaymentDiscount, discount.paymentDiscount),
          ],
          Divider(height: 1, thickness: 1, color: colors.border),
          row(
            Text(
              t.checkoutTotal,
              style: value.copyWith(fontWeight: FontWeight.w700),
            ),
            amount(order.price, total),
          ),
        ],
      ),
    );
  }
}

/// The coupon code beside the coupon discount line, for example "JAW20".
class _CouponChip extends StatelessWidget {
  const _CouponChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: AppLocalizations.of(context)!.orderCouponChipSemantics(code),
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('couponChip'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: colors.secondaryFixed.withValues(alpha: 0.4),
          borderRadius: AppRadius.rFull,
        ),
        child: Text(
          code,
          textDirection: TextDirection.ltr,
          style: AppTextStyles.labelMd.copyWith(color: colors.secondary),
        ),
      ),
    );
  }
}
