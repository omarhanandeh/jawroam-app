// Order details (11.1.1a/b/c) at `/esims/:id`: the "تفاصيل الطلب" bar with
// the order number under it, then the layout for the order's `status`:
// - `awaiting_payment`, `processing`, `cancelled`, `failed`: [PendingSection]
//   (11.1.1a; cancelled and failed are a read-only summary with the
//   reason);
// - `ready`: [ReadySection] (11.1.1b), which polls while the install data
//   is being prepared;
// - `active` / `expired`: [ActiveSection] (11.1.1c), with the usage;
//   expired greyed out and without install actions.
//
// Above it, while notifications are off and the order waits for its CliQ
// transfer or is being prepared: [PushOrderBanner].
//
// Pull to refresh reads the order again (and so the usage). A missing or unknown order (404
// `order_not_found`) shows the error view with the server's message.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/launchers.dart' show UriLauncher;
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/install_card.dart'
    show ShareLauncher, defaultShareLauncher;
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/domain/order.dart';
import '../../notifications/presentation/push_order_banner.dart';
import 'esim_details_controller.dart';
import 'widgets/active_section.dart';
import 'widgets/pending_section.dart';
import 'widgets/ready_section.dart';

class EsimDetailsPage extends ConsumerWidget {
  const EsimDetailsPage({
    super.key,
    required this.orderId,
    this.showPayment = false,
    this.platform,
    this.launcher,
    this.share = defaultShareLauncher,
    this.now,
  });

  final int orderId;

  /// Opens an awaiting-payment order with its CliQ transfer details
  /// showing (`?pay=1`, from checkout's "open order" card).
  final bool showPayment;

  /// The clock for the days left and "last updated"; now when `null`. For
  /// tests.
  final DateTime? now;

  /// For the install card's quick-install link; the theme's by default.
  final TargetPlatform? platform;

  /// Opens WhatsApp and quick install; the app's launcher when `null`. For
  /// tests.
  final UriLauncher? launcher;

  /// Opens the share sheet from the install card. For tests.
  final ShareLauncher share;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final provider = esimDetailsProvider(orderId);
    final result = ref.watch(provider);
    final order = result.value;

    final Widget body;
    if (order != null) {
      body = RefreshIndicator(
        onRefresh: () async {
          try {
            final _ = await ref.refresh(provider.future);
          } catch (_) {
            // The error view replaces the order; nothing else to do here.
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.xl + AppSpacing.sm,
          ),
          children: [
            if (watchPushOrderBanner(ref, order)) ...[
              PushOrderBanner(order: order),
              const SizedBox(height: AppSpacing.gutter),
            ],
            _section(order),
          ],
        ),
      );
    } else if (result.hasError && !result.isLoading) {
      body = SingleChildScrollView(
        child: ErrorView(
          error: result.error,
          onRetry: () => ref.invalidate(provider),
        ),
      );
    } else {
      body = const SkeletonList(card: true, count: 3);
    }

    return Scaffold(
      appBar: AppTopBar(
        title: t.orderDetailsTitle,
        subtitle: order == null ? null : '#${order.orderNumber}',
      ),
      body: body,
    );
  }

  Widget _section(Order order) => switch (order.status) {
    OrderStatus.ready => ReadySection(
      key: ValueKey(order.id),
      order: order,
      platform: platform,
      launcher: launcher,
      share: share,
    ),
    OrderStatus.active || OrderStatus.expired => ActiveSection(
      key: ValueKey(order.id),
      order: order,
      now: now,
      platform: platform,
      launcher: launcher,
      share: share,
    ),
    OrderStatus.awaitingPayment ||
    OrderStatus.processing ||
    OrderStatus.cancelled ||
    OrderStatus.failed => PendingSection(
      key: ValueKey(order.id),
      order: order,
      showPayment: showPayment,
      launcher: launcher,
    ),
  };
}
