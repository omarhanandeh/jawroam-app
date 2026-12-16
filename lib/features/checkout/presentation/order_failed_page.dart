// The order was cancelled or failed (`/checkout/failed/:orderId`; TASKS
// T-3.10). There's no Stitch frame: it's built from the shared pieces of 06
// and 06a.
//
// A red [ResultScreen] with a title for the status and the reason as the
// subtitle: an admin rejected the CliQ transfer (`cancel_reason:
// rejected`), any other cancellation, or a failure while preparing the
// eSIM. Then the order card with its status chip, the WhatsApp support row
// with the order number, and "رجوع للمتجر".
//
// The order is read once (06 hands over the one it just read); nothing
// polls here.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/result_screen.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../esims/presentation/install_polling.dart';
import '../domain/order.dart';
import 'widgets/order_result_widgets.dart';

/// Reads the order once.
class _OrderOnce extends OrderPoller {
  _OrderOnce(super.orderId);

  @override
  bool keepPolling(Order order) => false;
}

final _orderOnceProvider = NotifierProvider.autoDispose
    .family<_OrderOnce, AsyncValue<Order>, int>(_OrderOnce.new);

class OrderFailedPage extends ConsumerStatefulWidget {
  const OrderFailedPage({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.launcher,
  });

  final int orderId;

  /// The order as the page before last read it, so it isn't read again.
  final Order? initialOrder;

  /// Opens WhatsApp; `url_launcher` by default. For tests.
  final UriLauncher? launcher;

  /// The title for [order], or the generic one while it isn't known.
  static String titleFor(AppLocalizations t, Order? order) =>
      switch (order?.status) {
        OrderStatus.cancelled => t.orderCancelledTitle,
        OrderStatus.failed => t.orderFailedTitle,
        _ => t.orderFailedGenericTitle,
      };

  /// The reason line for [order], or `null` while it isn't known.
  static String? reasonFor(AppLocalizations t, Order? order) =>
      switch (order?.status) {
        OrderStatus.cancelled =>
          order!.cancelReason == CancelReason.rejected
              ? t.orderRejectedReason
              : t.orderCancelledReason,
        OrderStatus.failed => t.orderFailedReason,
        null => null,
        _ => t.orderFailedGenericReason,
      };

  @override
  ConsumerState<OrderFailedPage> createState() => _OrderFailedPageState();
}

class _OrderFailedPageState extends ConsumerState<OrderFailedPage>
    with WidgetsBindingObserver, PollingVisibility {
  @override
  OrderPoller get poller =>
      ref.read(_orderOnceProvider(widget.orderId).notifier);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOrder;
    if (initial != null && initial.id == widget.orderId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) poller.seed(initial);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final state = ref.watch(_orderOnceProvider(widget.orderId));
    final order = state.value;

    return ResultScreen(
      tone: ResultTone.failure,
      title: OrderFailedPage.titleFor(t, order),
      subtitle: OrderFailedPage.reasonFor(t, order),
      onClose: () => context.go(AppRoutes.store),
      footer: AppButton.text(
        label: t.orderBackToStore,
        onPressed: () => context.go(AppRoutes.store),
      ),
      children: [
        if (order != null) ...[
          ResultOrderCard.status(order: order),
          WhatsAppSupportCard.compact(
            title: t.orderSupportTitle,
            subtitle: t.orderSupportSubtitle,
            message: t.orderSupportMessage(order.orderNumber),
            launcher: widget.launcher,
          ),
        ] else if (state.hasError)
          OrderLoadError(onRetry: poller.retry)
        else
          const SkeletonCard(),
      ],
    );
  }
}
