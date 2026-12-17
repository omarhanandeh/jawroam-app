// Order details (11.1.1a/b/c) at `/esims/:id`: the "تفاصيل الطلب" bar with
// the order number under it, then the layout for the order's `status`:
// - `awaiting_payment`, `processing`, `cancelled`, `failed`: [PendingSection]
//   (11.1.1a; cancelled and failed are a read-only summary with the
//   reason);
// - `ready` (11.1.1b, T-4.5) and `active` / `expired` (11.1.1c, T-4.6):
//   until those sections exist, the same summary with the status card.
//
// Pull to refresh reads the order again. A missing or unknown order (404
// `order_not_found`) shows the error view with the server's message.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/launchers.dart' show UriLauncher;
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/domain/order.dart';
import 'esim_details_controller.dart';
import 'widgets/pending_section.dart';

class EsimDetailsPage extends ConsumerWidget {
  const EsimDetailsPage({super.key, required this.orderId, this.launcher});

  final int orderId;

  /// Opens WhatsApp; the app's launcher when `null`. For tests.
  final UriLauncher? launcher;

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
          children: [_section(order)],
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
    // 11.1.1b (T-4.5) and 11.1.1c (T-4.6) replace these with their own
    // sections; until then they show the summary.
    OrderStatus.awaitingPayment ||
    OrderStatus.processing ||
    OrderStatus.cancelled ||
    OrderStatus.failed ||
    OrderStatus.ready ||
    OrderStatus.active ||
    OrderStatus.expired => PendingSection(
      key: ValueKey(order.id),
      order: order,
      launcher: launcher,
    ),
  };
}
