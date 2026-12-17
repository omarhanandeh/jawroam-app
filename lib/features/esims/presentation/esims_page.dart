// My orders / شرائحي (11.1, 11.1a), from Stitch `7444793e` and `e20ec701`:
// the centred "طلباتي" bar, then the order cards 12px apart with 16px
// margins, and the WhatsApp FAB. `/account/orders` redirects here.
//
// - Guests see the in-tab login prompt; signing in returns to this tab.
// - Pull to refresh reads the first page again; scrolling to the end loads
//   the next page while `has_more` is true (API.md §6.4).
// - Actions by status: `ready` / `active` → "تفاصيل الشريحة" (eSIM
//   details), `awaiting_payment` → "كمّل الدفع" (complete payment); both
//   open the order details, where the CliQ details already are. No invoice
//   action (Post-MVP). Tapping a card also opens its details.
// - 11.1a: "ما عندك طلبات لسا" with "تصفّح الباقات", which opens the Store
//   tab.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/guest_login_prompt.dart';
import '../../../core/widgets/order_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/domain/order.dart';
import 'esims_controller.dart';

class EsimsPage extends ConsumerWidget {
  const EsimsPage({super.key});

  /// Room under the last card, so the FAB never covers its actions.
  static const double bottomPadding = 88;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final signedIn = ref.watch(
      sessionProvider.select((s) => s is SessionSignedIn),
    );
    return Scaffold(
      appBar: AppTopBar(title: t.esimsTitle),
      floatingActionButton: const WhatsAppFab(),
      body: signedIn
          ? const _OrdersBody()
          : const _Fill(child: GuestLoginPrompt(from: AppRoutes.esims)),
    );
  }
}

class _OrdersBody extends ConsumerWidget {
  const _OrdersBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final result = ref.watch(esimsControllerProvider);
    final controller = ref.read(esimsControllerProvider.notifier);
    final state = result.value;

    if (state == null) {
      if (result.hasError && !result.isLoading) {
        return _Fill(
          child: ErrorView(
            error: result.error,
            onRetry: () => ref.invalidate(esimsControllerProvider),
          ),
        );
      }
      return const SkeletonList(card: true, count: 4);
    }

    Future<void> refresh() async {
      try {
        await controller.refresh();
      } catch (_) {
        if (context.mounted) AppToast.show(context, t.esimsRefreshFailed);
      }
    }

    if (state.isEmpty) {
      return RefreshIndicator(
        onRefresh: refresh,
        child: _Fill(
          child: EmptyState(
            icon: Symbols.receipt_long,
            title: t.esimsEmptyTitle,
            subtitle: t.esimsEmptySubtitle,
            action: AppButton.primary(
              label: t.esimsBrowsePlans,
              trailingIcon: Symbols.arrow_forward,
              onPressed: () => context.go(AppRoutes.store),
            ),
          ),
        ),
      );
    }

    final orders = state.orders;
    final footer = state.hasMore || state.loadMoreError != null;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.separated(
        key: const PageStorageKey('esimsList'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.md,
          AppSpacing.screenMargin,
          EsimsPage.bottomPadding,
        ),
        itemCount: orders.length + (footer ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gutter),
        itemBuilder: (context, i) {
          if (i < orders.length) return _OrderItem(order: orders[i]);
          return _ListFooter(state: state, onLoadMore: controller.loadMore);
        },
      ),
    );
  }
}

/// One order card with the actions for its status.
class _OrderItem extends StatelessWidget {
  const _OrderItem({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    void open() => context.push(AppRoutes.esimDetails(order.id));
    return OrderCard(
      order: order,
      onTap: open,
      actions: switch (order.status) {
        OrderStatus.ready || OrderStatus.active => [
          OrderCardAction(
            icon: Symbols.sim_card,
            label: t.orderActionEsimDetails,
            onPressed: open,
          ),
        ],
        OrderStatus.awaitingPayment => [
          OrderCardAction(label: t.orderActionCompletePayment, onPressed: open),
        ],
        _ => const [],
      },
    );
  }
}

/// The end of the list: a spinner while the next page loads (it starts
/// loading as soon as this comes into view), or a retry after a failure.
class _ListFooter extends StatefulWidget {
  const _ListFooter({required this.state, required this.onLoadMore});

  final EsimsState state;
  final VoidCallback onLoadMore;

  @override
  State<_ListFooter> createState() => _ListFooterState();
}

class _ListFooterState extends State<_ListFooter> {
  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(_ListFooter old) {
    super.didUpdateWidget(old);
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    final s = widget.state;
    if (s.hasMore && !s.loadingMore && s.loadMoreError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLoadMore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    if (widget.state.loadMoreError != null) {
      return Column(
        children: [
          Text(
            t.esimsLoadMoreFailed,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
          AppButton.text(label: t.actionRetry, onPressed: widget.onLoadMore),
        ],
      );
    }
    return Semantics(
      label: t.loadingLabel,
      child: SizedBox(
        height: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.cyanLight,
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] centred in the space below the bar, scrollable so pull to
/// refresh and large text work.
class _Fill extends StatelessWidget {
  const _Fill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Center(child: child),
        ),
      ),
    ),
  );
}
