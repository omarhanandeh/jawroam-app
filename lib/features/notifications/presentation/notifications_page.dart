// Notifications / الإشعارات (11.7, Stitch `ac577a51`), simplified for v1:
// the 56px bar with back, the title and "تحديد الكل كمقروء"; the "الكل" and
// "غير مقروءة (n)" tabs on white; then the entries in Today / Yesterday /
// Earlier groups (12/600 muted headings, cards 10px apart, groups 20px
// apart), with pull to refresh and paging.
//
// - Opened from the bell on 01a or حسابي, in that tab (`/store/notifications`,
//   `/account/notifications`); the router sends guests to login and closes
//   it while `features.notifications_inbox` is off.
// - Tapping a card marks it read and opens its order (Order details, under
//   شرائحي, like a tapped push). An entry without an order is only marked
//   read. No buttons on the cards in v1, and no promo entries.
// - The tabs are the app's `UnderlineTabs` (PLAN §3), not the frame's
//   start-aligned ones; each list loads the first time its tab shows.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/bidi.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/underline_tabs.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/inbox_groups.dart';
import '../domain/inbox_notification.dart';
import 'inbox_controller.dart';
import 'notification_card.dart';
import 'unread_count.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  int _tab = 0;

  /// The tabs shown so far: each list loads the first time.
  final Set<int> _opened = {0};

  bool _markingAll = false;

  Future<void> _markAll() async {
    final t = AppLocalizations.of(context)!;
    setState(() => _markingAll = true);
    try {
      await ref.read(inboxActionsProvider).markAllRead();
    } catch (_) {
      if (mounted) AppToast.show(context, t.notificationsMarkAllFailed);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final count = ref.watch(unreadNotificationsProvider);
    final canMarkAll = (count ?? 0) > 0 && !_markingAll;

    return Scaffold(
      appBar: AppTopBar(
        title: t.notificationsTitle,
        actions: [
          TextButton(
            key: const ValueKey('markAllRead'),
            onPressed: canMarkAll ? _markAll : null,
            style: TextButton.styleFrom(
              foregroundColor: colors.secondary,
              disabledForegroundColor: colors.textMuted,
              minimumSize: const Size(
                AppSpacing.minTouchTarget,
                AppSpacing.minTouchTarget,
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              // Merged with the inherited style, to keep the theme's font.
              textStyle: DefaultTextStyle.of(context).style
                  .merge(AppTextStyles.labelMd),
            ),
            child: Text(t.notificationsMarkAllRead),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D000000),
                  offset: Offset(0, 1),
                  blurRadius: 2,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: UnderlineTabs(
                labels: [
                  t.notificationsTabAll,
                  count == null
                      ? t.notificationsTabUnread
                      : t.notificationsTabUnreadCount(ltrIsolate('$count')),
                ],
                selected: _tab,
                onChanged: (i) => setState(() {
                  _tab = i;
                  _opened.add(i);
                }),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                for (var i = 0; i < 2; i++)
                  _opened.contains(i)
                      ? _InboxList(unreadOnly: i == 1)
                      : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InboxList extends ConsumerWidget {
  const _InboxList({required this.unreadOnly});

  final bool unreadOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final provider = inboxControllerProvider(unreadOnly);
    final result = ref.watch(provider);
    final state = result.value;

    if (state == null) {
      if (result.hasError && !result.isLoading) {
        return _Fill(
          child: ErrorView(
            error: result.error,
            onRetry: () => ref.invalidate(provider),
          ),
        );
      }
      return const SkeletonList(card: true, count: 5);
    }

    Future<void> refresh() async {
      try {
        await ref.read(provider.notifier).refresh();
      } catch (_) {
        if (context.mounted) {
          AppToast.show(context, t.notificationsRefreshFailed);
        }
      }
    }

    if (state.isEmpty) {
      return RefreshIndicator(
        onRefresh: refresh,
        child: _Fill(
          child: unreadOnly
              ? EmptyState(
                  icon: Symbols.notifications_off,
                  title: t.notificationsUnreadEmptyTitle,
                  subtitle: t.notificationsUnreadEmptySubtitle,
                )
              : EmptyState(
                  icon: Symbols.notifications,
                  title: t.notificationsEmptyTitle,
                  subtitle: t.notificationsEmptySubtitle,
                ),
        ),
      );
    }

    final locale = Localizations.localeOf(context);
    final now = ref.watch(inboxClockProvider)();
    final rows = <Widget>[];
    for (final (group, items) in groupInbox(state.items, now)) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpacing.lg));
      rows.add(_GroupHeading(group));
      for (final n in items) {
        rows
          ..add(const SizedBox(height: 10))
          ..add(
            NotificationCard(
              key: ValueKey('notification-${n.id}'),
              notification: n,
              time: formatInboxTime(n.createdAt, locale, now),
              onTap: () => _open(context, ref, n),
            ),
          );
      }
    }
    if (state.hasMore || state.loadMoreError != null) {
      rows
        ..add(const SizedBox(height: AppSpacing.gutter))
        ..add(
          _ListFooter(
            state: state,
            onLoadMore: ref.read(provider.notifier).loadMore,
          ),
        );
    }

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        key: PageStorageKey('inbox-$unreadOnly'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.md,
          AppSpacing.screenMargin,
          AppSpacing.xl,
        ),
        children: rows,
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, InboxNotification n) {
    ref.read(inboxActionsProvider).markRead(n);
    final orderId = n.orderId;
    if (orderId != null) context.go(AppRoutes.esimDetails(orderId));
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.group);

  final InboxGroup group;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Semantics(
        header: true,
        child: Text(
          switch (group) {
            InboxGroup.today => t.notificationsGroupToday,
            InboxGroup.yesterday => t.notificationsGroupYesterday,
            InboxGroup.earlier => t.notificationsGroupEarlier,
          },
          style: AppTextStyles.labelMd.copyWith(
            color: AppColors.of(context).textMuted,
          ),
        ),
      ),
    );
  }
}

/// The end of the list: a spinner while the next page loads (it starts as
/// soon as this shows), or a retry after a failure.
class _ListFooter extends StatefulWidget {
  const _ListFooter({required this.state, required this.onLoadMore});

  final InboxState state;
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
            t.notificationsLoadMoreFailed,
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

/// [child] centred in the space below the tabs, scrollable so pull to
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
        child: Center(child: child),
      ),
    ),
  );
}
