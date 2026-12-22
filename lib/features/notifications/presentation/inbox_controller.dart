// The lists of the notifications inbox (11.7): one per tab, "الكل" and
// "غير مقروءة" (`GET /notifications`, with `unread=1` for the second; API.md
// §5.7), loaded a page at a time like شرائحي (`EsimsController`).
//
// - Each list loads when its tab first shows, again on pull to refresh and
//   when the language changes (the server renders the texts).
// - Every answer's `unread_count` updates the bells and the tab label.
// - Opening an entry marks it read at once on screen, in both lists, and
//   tells the server (§5.8); "mark all read" does the same for all (§5.9).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/pagination.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../data/notifications_repository.dart';
import '../domain/inbox_notification.dart';
import 'unread_count.dart';

/// The entries of one tab shown so far.
class InboxState {
  const InboxState({
    required this.items,
    required this.pagination,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<InboxNotification> items;
  final Pagination pagination;
  final bool loadingMore;

  /// Why the last "load more" failed, or `null`.
  final Object? loadMoreError;

  bool get hasMore => pagination.hasMore;
  bool get isEmpty => items.isEmpty && !hasMore;

  InboxState copyWith({
    List<InboxNotification>? items,
    Pagination? pagination,
    bool? loadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) => InboxState(
    items: items ?? this.items,
    pagination: pagination ?? this.pagination,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreError: clearLoadMoreError
        ? null
        : loadMoreError ?? this.loadMoreError,
  );
}

class InboxController extends AsyncNotifier<InboxState> {
  InboxController(this.unreadOnly);

  /// The Unread tab's list.
  final bool unreadOnly;

  static const int perPage = Pagination.defaultPerPage;

  NotificationsRepository get _repo =>
      ref.read(notificationsRepositoryProvider);

  @override
  Future<InboxState> build() async {
    ref.watch(apiLanguageCodeProvider);
    ref.watch(sessionProvider.select((s) => s.token));
    return _first();
  }

  Future<InboxState> _first() async {
    final page = await _repo.list(perPage: perPage, unreadOnly: unreadOnly);
    _count(page.unreadCount);
    return InboxState(items: page.items, pagination: page.pagination);
  }

  void _count(int count) =>
      ref.read(unreadNotificationsProvider.notifier).set(count);

  /// Reads the first page again, keeping the list on screen; throws when
  /// it fails, so pull to refresh can stop.
  Future<void> refresh() async {
    final next = await _first();
    if (ref.mounted) state = AsyncData(next);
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
    bool stale() => !ref.mounted || !identical(state.value, loading);
    try {
      final page = await _repo.list(
        page: current.pagination.page + 1,
        perPage: perPage,
        unreadOnly: unreadOnly,
      );
      if (stale()) return;
      _count(page.unreadCount);
      final seen = {for (final n in current.items) n.id};
      state = AsyncData(
        current.copyWith(
          items: [
            ...current.items,
            for (final n in page.items)
              if (!seen.contains(n.id)) n,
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

  /// Shows [ids] as read at [at]; every entry when [ids] is `null`. The
  /// Unread tab keeps a single read entry until it's loaded again, so the
  /// list doesn't jump under the user's finger, but empties on "mark all".
  void showRead(Set<String>? ids, DateTime at) {
    final current = state.value;
    if (current == null) return;
    if (ids == null && unreadOnly) {
      state = AsyncData(
        current.copyWith(
          items: const [],
          pagination: Pagination(
            page: 1,
            perPage: current.pagination.perPage,
            total: 0,
            hasMore: false,
          ),
        ),
      );
      return;
    }
    state = AsyncData(
      current.copyWith(
        items: [
          for (final n in current.items)
            ids == null || ids.contains(n.id) ? n.markedRead(at) : n,
        ],
      ),
    );
  }
}

final inboxControllerProvider = AsyncNotifierProvider.autoDispose
    .family<InboxController, InboxState, bool>(
      InboxController.new,
      retry: (_, _) => null,
    );

/// The inbox's actions, shared by both tabs.
final inboxActionsProvider = Provider<InboxActions>(InboxActions.new);

class InboxActions {
  InboxActions(this._ref);

  final Ref _ref;

  UnreadNotificationsNotifier get _counter =>
      _ref.read(unreadNotificationsProvider.notifier);

  /// Opening [notification]: marks it read, on screen at once and then on
  /// the server (§5.8). A failed mark only reads the count again; the entry
  /// stays read on screen until the next load.
  void markRead(InboxNotification notification) {
    if (!notification.isUnread) return;
    _showRead({notification.id});
    final count = _ref.read(unreadNotificationsProvider);
    if (count != null) _counter.set(count - 1);
    unawaited(
      _ref
          .read(notificationsRepositoryProvider)
          .markRead(notification.id)
          .then(
            (r) => _counter.set(r.unreadCount),
            onError: (Object _) => _counter.refresh(),
          ),
    );
  }

  /// "تحديد الكل كمقروء" (§5.9). Throws when the request fails; nothing
  /// changes on screen then.
  Future<void> markAllRead() async {
    final count = await _ref
        .read(notificationsRepositoryProvider)
        .markAllRead();
    _showRead(null);
    _counter.set(count);
  }

  void _showRead(Set<String>? ids) {
    final at = _ref.read(inboxClockProvider)();
    for (final tab in const [false, true]) {
      final provider = inboxControllerProvider(tab);
      if (_ref.read(provider.exists)) {
        _ref.read(provider.notifier).showRead(ids, at);
      }
    }
  }
}
