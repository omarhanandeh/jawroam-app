// Payment success (06a; Stitch `fee2d019`; TASKS T-3.10).
//
// The green check, "تم الشراء بنجاح", the WhatsApp chip with the user's
// phone, the order card with the payment method and order number, the
// compact install card (quick install, "عرض رمز QR"), and "رجوع للمتجر".
//
// While the order is `ready` and `install.available` is `false`, the install
// card shows "being prepared" and the page reads the order every 15 seconds,
// only while visible, until the install data is there
// ([InstallPollingController], API.md §6.5). The subtitle then says the
// eSIM is on its way instead of "we sent it".
//
// The page normally opens from 06 with the order 06 just read, so it doesn't
// read it again at once. Opened with an order that isn't confirmed (a deep
// link), it moves to 06 or the failure page instead.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/install_card.dart';
import '../../../core/widgets/result_screen.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../esims/presentation/install_polling.dart';
import '../domain/order.dart';
import 'order_polling_controller.dart' show OrderPollOutcome;
import 'widgets/order_result_widgets.dart';

class PaymentSuccessPage extends ConsumerStatefulWidget {
  const PaymentSuccessPage({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.platform,
    this.launcher,
    this.share = defaultShareLauncher,
  });

  final int orderId;

  /// The order as 06 last read it, so it isn't read again at once.
  final Order? initialOrder;

  /// For the install card; the theme's platform by default.
  final TargetPlatform? platform;

  /// Opens the quick-install link; `url_launcher` by default. For tests.
  final UriLauncher? launcher;

  /// Opens the share sheet. For tests.
  final ShareLauncher share;

  @override
  ConsumerState<PaymentSuccessPage> createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends ConsumerState<PaymentSuccessPage>
    with WidgetsBindingObserver, PollingVisibility {
  bool _left = false;

  @override
  OrderPoller get poller =>
      ref.read(installPollingControllerProvider(widget.orderId).notifier);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOrder;
    // Before the first visibility update, which is also after the frame.
    if (initial != null && initial.id == widget.orderId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) poller.seed(initial);
      });
    }
  }

  void _leave(String location, Order order) {
    if (_left) return;
    _left = true;
    stopPolling();
    context.pushReplacement(location, extra: order);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final provider = installPollingControllerProvider(widget.orderId);
    ref.listen(provider, (_, next) {
      final order = next.value;
      if (order == null) return;
      switch (OrderPollOutcome.of(order.status)) {
        case OrderPollOutcome.confirmed:
          break;
        case OrderPollOutcome.waiting:
          _leave(AppRoutes.checkoutPending(order.id), order);
        case OrderPollOutcome.failed:
          _leave(AppRoutes.checkoutFailed(order.id), order);
      }
    });
    final state = ref.watch(provider);
    final phone = ref.watch(sessionProvider.select((s) => s.user?.phone));
    final order = state.value;
    final install = order?.esim?.install ?? EsimInstall.fromJson(null);

    return ResultScreen(
      tone: ResultTone.success,
      title: t.orderSuccessTitle,
      subtitle: install.available
          ? t.orderSuccessSubtitle
          : t.orderSuccessPreparingSubtitle,
      badge: phone == null ? null : WhatsAppPhoneChip(phone: phone),
      onClose: () => context.go(AppRoutes.store),
      footer: AppButton.text(
        label: t.orderBackToStore,
        onPressed: () => context.go(AppRoutes.store),
      ),
      children: [
        if (order != null) ...[
          ResultOrderCard.success(order: order),
          InstallCard(
            install: install,
            look: InstallCardLook.compact,
            platform: widget.platform,
            launcher: widget.launcher,
            share: widget.share,
          ),
        ] else if (state.hasError)
          OrderLoadError(onRetry: poller.retry)
        else ...[
          const SkeletonCard(),
          const SkeletonCard(),
        ],
      ],
    );
  }
}
