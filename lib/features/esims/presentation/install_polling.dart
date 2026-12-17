// Reading an order again and again while a page waits on it (API.md §6.5),
// shared by 06 (pending), 06a (success) and 11.1.1b (ready to install;
// T-4.5).
//
// - [OrderPoller] reads `GET /esims/{id}`, then again every
//   [OrderPoller.interval] for as long as [OrderPoller.keepPolling] says,
//   and only while its page is visible. A poll that falls due while the page
//   is hidden waits and runs as soon as the page is visible again, so two
//   reads are never less than 15 seconds apart (the user's own retry
//   aside).
// - [InstallPollingController] is the poller of 06a and 11.1.1b: it keeps
//   reading while the order is `ready` and `install.available` is `false`
//   ("being prepared"), and stops once the install data is there or the
//   status changes.
// - [PollingVisibility] is the page side: it tells the poller whether the
//   page is on screen (its route isn't covered, its shell branch isn't
//   hidden) and the app is in the foreground.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../checkout/domain/order.dart';
import '../data/orders_repository.dart';

/// Reads the order [orderId] while its page is visible and [keepPolling]
/// is true. The state is the last order read; an error only while no order
/// has been read yet.
abstract class OrderPoller extends Notifier<AsyncValue<Order>> {
  OrderPoller(this.orderId);

  final int orderId;

  /// The shortest time between two polls.
  static const Duration interval = Duration(seconds: 15);

  bool _visible = false;
  bool _due = true;
  bool _inFlight = false;
  bool _stopped = false;
  Timer? _timer;

  /// Whether to read [order] again after [interval].
  bool keepPolling(Order order);

  @override
  AsyncValue<Order> build() {
    ref.onDispose(() {
      _stopped = true;
      _timer?.cancel();
    });
    return const AsyncLoading();
  }

  /// Whether polling has ended: the last order read needs no more reads.
  bool get isFinished {
    final order = state.value;
    return order != null && !keepPolling(order);
  }

  /// Starts from [order], already read by the page before (06 hands its
  /// order to 06a), instead of reading it again at once. The next read
  /// comes after [interval], if [keepPolling] wants one. Does nothing once
  /// an order has been read.
  void seed(Order order) {
    if (state.hasValue || _inFlight) return;
    state = AsyncData(order);
    _due = false;
    _schedule();
  }

  /// Takes [order], read by the page itself (11.1.1b's pull to refresh), as
  /// the latest, and counts the next read from now. Unlike [seed] it
  /// replaces an order already read.
  void replace(Order order) {
    if (_stopped || order.id != orderId) return;
    _timer?.cancel();
    state = AsyncData(order);
    _due = false;
    _schedule();
  }

  /// The page became visible or hidden. Becoming visible runs a poll that
  /// fell due while hidden (and the first one).
  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    if (visible && _due) unawaited(_fetch());
  }

  /// Reads the order now (the error state's retry).
  Future<void> retry() => _fetch();

  Future<void> _fetch() async {
    if (_inFlight || _stopped || isFinished) return;
    _inFlight = true;
    _due = false;
    _timer?.cancel();
    final previous = state.value;
    if (previous == null) state = const AsyncLoading();
    try {
      final order = await ref.read(ordersRepositoryProvider).get(orderId);
      if (_stopped) return;
      state = AsyncData(order);
    } catch (error, stack) {
      if (_stopped) return;
      // A failed poll keeps the order on screen and tries again later;
      // only the first read shows an error.
      if (previous == null) state = AsyncError(error, stack);
    } finally {
      _inFlight = false;
    }
    if (_stopped || state.hasError) return;
    _schedule();
  }

  void _schedule() {
    if (_stopped || isFinished) return;
    _timer?.cancel();
    _timer = Timer(interval, () {
      _due = true;
      if (_visible) unawaited(_fetch());
    });
  }
}

/// Whether [order] is ready but its install data isn't there yet ("being
/// prepared"): 06a and 11.1.1b keep reading it.
bool installBeingPrepared(Order order) =>
    order.status == OrderStatus.ready &&
    !(order.esim?.install.available ?? false);

/// The poller of 06a and 11.1.1b.
class InstallPollingController extends OrderPoller {
  InstallPollingController(super.orderId);

  @override
  bool keepPolling(Order order) => installBeingPrepared(order);
}

final installPollingControllerProvider = NotifierProvider.autoDispose
    .family<InstallPollingController, AsyncValue<Order>, int>(
      InstallPollingController.new,
    );

/// Tells an [OrderPoller] whether the page is visible: on screen (a route
/// covered by another one, or a hidden shell branch, has its tickers off)
/// and the app in the foreground.
///
/// Mix it in after [WidgetsBindingObserver]
/// (`with WidgetsBindingObserver, PollingVisibility`). Call [stopPolling]
/// before leaving the page for good.
mixin PollingVisibility<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  bool _resumed = true;
  bool _onScreen = false;
  bool _stoppedPolling = false;

  /// The page's poller.
  OrderPoller get poller;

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
    _onScreen = TickerMode.valuesOf(context).enabled;
    // Not while building: changing the poller rebuilds its listeners.
    WidgetsBinding.instance.addPostFrameCallback((_) => _apply());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _apply();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Stops polling for good, for example before replacing the page.
  void stopPolling() {
    _stoppedPolling = true;
    _apply();
  }

  void _apply() {
    if (mounted) poller.setVisible(_onScreen && _resumed && !_stoppedPolling);
  }
}
