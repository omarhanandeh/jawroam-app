// Order received, CliQ pending (06; Stitch `11114167`, titled "06a - Payment
// Pending" there; TASKS T-3.9).
//
// The amber clock, "استلمنا طلبك", the subtitle "رح نأكد طلبك أول ما يوصلنا
// التحويل." (an admin confirms CliQ transfers by hand, so the design's
// "usually under a minute" line isn't used), the WhatsApp chip with the
// user's phone, the order card with "بانتظار التأكيد", then a card with
// "متابعة الطلب" (track order) and the WhatsApp link "حوّلت وما وصلتني
// الشريحة؟" with the order number prefilled, and "رجوع للمتجر".
//
// The page polls the order ([OrderPollingController]) while it's visible:
// `ready` / `active` replaces it with 06a, `cancelled` / `failed` with the
// failure page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/result_screen.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/order.dart';
import 'order_polling_controller.dart';
import 'widgets/checkout_sections.dart' show CheckoutCard;
import 'widgets/order_result_widgets.dart';

class PaymentPendingPage extends ConsumerStatefulWidget {
  const PaymentPendingPage({super.key, required this.orderId, this.launcher});

  final int orderId;

  /// Opens WhatsApp; `url_launcher` by default. For tests.
  final UriLauncher? launcher;

  @override
  ConsumerState<PaymentPendingPage> createState() => _PaymentPendingPageState();
}

class _PaymentPendingPageState extends ConsumerState<PaymentPendingPage>
    with WidgetsBindingObserver {
  bool _resumed = true;
  bool _onScreen = false;
  bool _left = false;

  OrderPollingController get _poller =>
      ref.read(orderPollingControllerProvider(widget.orderId).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A route covered by another one, or a hidden shell branch, has its
    // tickers off: the page isn't visible then.
    _onScreen = TickerMode.valuesOf(context).enabled;
    _updateVisibility(defer: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _updateVisibility();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Tells the poller whether the page is visible. [defer] waits for the
  /// end of the frame, for calls made while building.
  void _updateVisibility({bool defer = false}) {
    void apply() {
      if (mounted) _poller.setVisible(_onScreen && _resumed && !_left);
    }

    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  void _leave(String location) {
    if (_left) return;
    _left = true;
    _poller.setVisible(false);
    context.pushReplacement(location);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final provider = orderPollingControllerProvider(widget.orderId);
    ref.listen(provider, (_, next) {
      final order = next.value;
      if (order == null) return;
      switch (OrderPollOutcome.of(order.status)) {
        case OrderPollOutcome.waiting:
          break;
        case OrderPollOutcome.confirmed:
          _leave(AppRoutes.checkoutSuccess(order.id));
        case OrderPollOutcome.failed:
          _leave(AppRoutes.checkoutFailed(order.id));
      }
    });
    final state = ref.watch(provider);
    final phone = ref.watch(sessionProvider.select((s) => s.user?.phone));
    final order = state.value;

    return ResultScreen(
      tone: ResultTone.pending,
      title: t.orderPendingTitle,
      subtitle: t.orderPendingSubtitle,
      badge: phone == null ? null : WhatsAppPhoneChip(phone: phone),
      onClose: () => context.go(AppRoutes.store),
      footer: AppButton.text(
        label: t.orderBackToStore,
        onPressed: () => context.go(AppRoutes.store),
      ),
      children: [
        if (order != null)
          ResultOrderCard.pending(order: order)
        else if (state.hasError)
          _LoadError(onRetry: _poller.retry)
        else
          const SkeletonCard(),
        CheckoutCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton.secondary(
                label: t.orderTrack,
                expand: true,
                onPressed: () =>
                    context.go(AppRoutes.esimDetails(widget.orderId)),
              ),
              if (order != null)
                _NoEsimLink(order: order, launcher: widget.launcher),
            ],
          ),
        ),
      ],
    );
  }
}

/// "حوّلت وما وصلتني الشريحة؟" opening WhatsApp support with the order
/// number. Hidden when there's no support URL.
class _NoEsimLink extends ConsumerWidget {
  const _NoEsimLink({required this.order, this.launcher});

  final Order order;
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = supportWhatsAppUrl(ref);
    if (url == null) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Center(
        child: InkWell(
          onTap: () => openSupportChat(
            context,
            url: url,
            message: t.orderNoEsimMessage(order.orderNumber),
            launcher: launcher,
          ),
          borderRadius: AppRadius.rMd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WhatsAppLogo(size: 16, color: colors.whatsapp),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      t.orderNoEsim,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelLg.copyWith(
                        color: colors.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first read of the order failed: a short message with retry, in the
/// order card's place.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return CheckoutCard(
      child: Column(
        children: [
          Text(
            t.orderLoadFailed,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton.text(label: t.actionRetry, onPressed: onRetry),
        ],
      ),
    );
  }
}
