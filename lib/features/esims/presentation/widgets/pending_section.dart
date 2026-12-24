// Order details for an order that isn't ready yet (11.1.1a, Stitch
// `0039c240`), and the read-only summary of a cancelled or failed order:
// - the status card: amber "بانتظار الدفع" (awaiting payment), "قيد
//   التجهيز" (processing) with the "being prepared" message, or the cancel
//   or failure reason;
// - the package card and the payment card;
// - for `awaiting_payment` with CliQ details, "كمّل الدفع" (complete
//   payment), which opens the transfer details from the order's `cliq`
//   block (alias, amount and reference); no extra call (API.md §6.5);
//   a CliQ order without that block shows `CliqMissingNotice` instead;
// - the WhatsApp row, with the order number in the message.
//
// No "إلغاء الطلب" (cancel order): it's Post-MVP.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/launchers.dart' show UriLauncher;
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/whatsapp_support_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/domain/order.dart';
import '../../../checkout/presentation/order_failed_page.dart';
import '../../../checkout/presentation/widgets/checkout_sections.dart'
    show CheckoutCard, CheckoutHeading;
import '../../../checkout/presentation/widgets/cliq_details.dart';
import '../../../checkout/presentation/widgets/cliq_missing_notice.dart';
import 'order_details_cards.dart';
import 'order_payment_card.dart';

class PendingSection extends StatefulWidget {
  const PendingSection({
    super.key,
    required this.order,
    this.showPayment = false,
    this.launcher,
  });

  final Order order;

  /// Starts with the transfer details open, as after "كمّل الدفع".
  final bool showPayment;

  /// Opens WhatsApp; the app's launcher when `null`. For tests.
  final UriLauncher? launcher;

  @override
  State<PendingSection> createState() => _PendingSectionState();
}

class _PendingSectionState extends State<PendingSection> {
  late bool _showCliq = widget.showPayment;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final order = widget.order;
    final cliq = order.cliq;
    final canPay = order.status == OrderStatus.awaitingPayment && cliq != null;

    final message = switch (order.status) {
      OrderStatus.awaitingPayment =>
        cliq == null ? null : t.orderAwaitingPaymentMessage,
      OrderStatus.processing => t.orderProcessingMessage,
      OrderStatus.cancelled ||
      OrderStatus.failed => OrderFailedPage.reasonFor(t, order),
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gutter,
      children: [
        OrderStatusCard(status: order.status, message: message),
        OrderPackageCard(order: order),
        OrderPaymentCard(order: order),
        if (canPay) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: AppButton.primary(
              label: _showCliq
                  ? t.orderHidePaymentDetails
                  : t.orderActionCompletePayment,
              trailingIcon: _showCliq
                  ? Symbols.expand_less
                  : Symbols.arrow_forward,
              expand: true,
              onPressed: () => setState(() => _showCliq = !_showCliq),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: AlignmentDirectional.topCenter,
            child: _showCliq
                ? CheckoutCard(
                    key: const ValueKey('orderCliqDetails'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CheckoutHeading(t.orderCliqDetailsTitle),
                        const SizedBox(height: 12),
                        CliqDetailsView(cliq: cliq),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          // Nothing to transfer to: say so, with WhatsApp for the details.
          child: cliqDetailsMissing(order)
              ? CliqMissingNotice(order: order, launcher: widget.launcher)
              : WhatsAppSupportCard.compact(
                  title: t.orderSupportTitle,
                  subtitle: t.orderSupportSubtitle,
                  message: t.orderSupportMessage(order.orderNumber),
                  launcher: widget.launcher,
                ),
        ),
      ],
    );
  }
}
