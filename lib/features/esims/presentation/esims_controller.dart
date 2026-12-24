// State of My orders / شرائحي (11.1): `GET /esims?page=&per_page=` (API.md
// §6.4), newest first, loaded a page at a time.
//
// - The first page loads when the tab opens for a signed-in user, again on
//   pull to refresh, and when the user or the language changes (destination
//   names are localised by the server).
// - [EsimsController.loadMore] adds the next page while `has_more` is true.
//   A failed "load more" keeps the orders already shown and offers a retry
//   at the end of the list.
// - No automatic retry: the errors have buttons.
// - It reads the first page again, keeping the orders on screen, whenever
//   they may have changed ([reloadEsims]): an order was created at checkout,
//   the tab is opened, the app comes back to the foreground, a push arrives
//   (`PushController`), the inbox gets a new entry (its unread count grows),
//   or an order's details show another status than its card.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/pagination.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../checkout/domain/order.dart';
import '../../notifications/presentation/unread_count.dart';
import '../data/orders_repository.dart';

/// The orders shown so far.
class EsimsState {
  const EsimsState({
    required this.orders,
    required this.pagination,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<Order> orders;

  /// The last page read.
  final Pagination pagination;

  /// Whether the next page is being read.
  final bool loadingMore;

  /// Why the last "load more" failed, or `null`.
  final Object? loadMoreError;

  bool get hasMore => pagination.hasMore;
  bool get isEmpty => orders.isEmpty && !hasMore;

  EsimsState copyWith({
    List<Order>? orders,
    Pagination? pagination,
    bool? loadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) => EsimsState(
    orders: orders ?? this.orders,
    pagination: pagination ?? this.pagination,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreError: clearLoadMoreError
        ? null
        : loadMoreError ?? this.loadMoreError,
  );
}

class EsimsController extends AsyncNotifier<EsimsState> {
  /// Orders per request.
  static const int perPage = Pagination.defaultPerPage;

  @override
  Future<EsimsState> build() async {
    ref.watch(apiLanguageCodeProvider);
    // Only the signed-in user's token matters; a refreshed user object
    // doesn't reload the list.
    final session = ref.watch(
      sessionProvider.select((s) => s is SessionSignedIn ? s.token : null),
    );
    if (session == null) {
      return const EsimsState(orders: [], pagination: _none);
    }
    // Back in the foreground: an admin may have approved an order meanwhile.
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(reload(ifOlderThan: resumeInterval)),
    );
    ref.onDispose(lifecycle.dispose);
    // A new inbox entry is about an order (API.md §5.7).
    ref.listen(unreadNotificationsProvider, (previous, next) {
      if (previous != null && next != null && next > previous) {
        unawaited(reload());
      }
    });
    final page = await ref
        .read(ordersRepositoryProvider)
        .list(perPage: perPage);
    _loadedAt = clock.now();
    return EsimsState(orders: page.items, pagination: page.pagination);
  }

  /// A resume sooner than this after the last read doesn't read again (a
  /// system dialog also "resumes" the app).
  static const Duration resumeInterval = Duration(seconds: 15);

  DateTime? _loadedAt;
  Future<void>? _reloading;

  /// Reads the first page again because the orders may have changed. Never
  /// throws and shows no spinner: the orders on screen stay until the new
  /// ones arrive, and a failure keeps them. With nothing loaded yet (an
  /// error view, or the first load in flight) the list loads from scratch.
  ///
  /// With [ifOlderThan], does nothing when the list was read more recently
  /// than that.
  Future<void> reload({Duration? ifOlderThan}) {
    final loadedAt = _loadedAt;
    if (ifOlderThan != null &&
        loadedAt != null &&
        clock.now().difference(loadedAt) < ifOlderThan) {
      return Future.value();
    }
    if (state.value == null) {
      if (!state.isLoading) ref.invalidateSelf();
      return Future.value();
    }
    return _reloading ??= () async {
      try {
        await refresh();
      } catch (_) {
        // The orders on screen stay; pull to refresh says why it failed.
      } finally {
        _reloading = null;
      }
    }();
  }

  /// [order] as its details page just read it: when its card shows another
  /// status (or doesn't exist yet), the list is read again.
  void seen(Order order) {
    final orders = state.value?.orders;
    if (orders == null) return;
    for (final listed in orders) {
      if (listed.id == order.id) {
        if (listed.status != order.status) unawaited(reload());
        return;
      }
    }
  }

  /// Reads the first page again. Keeps the orders on screen while it runs,
  /// and throws when it fails, so pull to refresh can stop.
  Future<void> refresh() async {
    final page = await ref
        .read(ordersRepositoryProvider)
        .list(perPage: perPage);
    if (!ref.mounted) return;
    _loadedAt = clock.now();
    state = AsyncData(
      EsimsState(orders: page.items, pagination: page.pagination),
    );
  }

  /// Adds the next page, once at a time, while there's one.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        state.isLoading ||
        current.loadingMore ||
        !current.hasMore) {
      return;
    }
    final loading = current.copyWith(
      loadingMore: true,
      clearLoadMoreError: true,
    );
    state = AsyncData(loading);
    // The list was refreshed or rebuilt meanwhile: drop this page.
    bool stale() => !identical(state.value, loading);
    try {
      final page = await ref
          .read(ordersRepositoryProvider)
          .list(page: current.pagination.page + 1, perPage: perPage);
      if (stale()) return;
      final seen = {for (final o in current.orders) o.id};
      state = AsyncData(
        current.copyWith(
          orders: [
            ...current.orders,
            for (final o in page.items)
              if (!seen.contains(o.id)) o,
          ],
          pagination: page.pagination,
          loadingMore: false,
        ),
      );
    } catch (error) {
      if (stale()) return;
      state = AsyncData(
        current.copyWith(loadingMore: false, loadMoreError: error),
      );
    }
  }
}

const Pagination _none = Pagination(
  page: 1,
  perPage: EsimsController.perPage,
  total: 0,
  hasMore: false,
);

final esimsControllerProvider =
    AsyncNotifierProvider<EsimsController, EsimsState>(
      EsimsController.new,
      retry: (_, _) => null,
    );

/// Reads the orders list again, if it has been opened ([EsimsController
/// .reload]): call it when an order was created or may have changed. Does
/// nothing before the tab was ever opened; it then loads fresh anyway.
void reloadEsims(Ref ref) {
  if (ref.read(esimsControllerProvider.exists)) {
    unawaited(ref.read(esimsControllerProvider.notifier).reload());
  }
}
