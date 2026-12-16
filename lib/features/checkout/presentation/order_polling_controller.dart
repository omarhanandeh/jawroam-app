// Polls `GET /esims/{id}` for an order waiting for an admin (06; TASKS
// T-3.9), at most every 15 seconds and only while the page is visible
// (API.md §6.5).
//
// The page tells the controller when it's visible ([OrderPollingController
// .setVisible]). Nothing is fetched while it's hidden: a poll that falls due
// then waits, and runs as soon as the page is visible again. So two reads
// are never less than [OrderPollingController.interval] apart, except for
// the user's own retry.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../esims/data/orders_repository.dart';
import '../domain/order.dart';

/// Where a polled order stands for 06.
enum OrderPollOutcome {
  /// `awaiting_payment` or `processing`: keep waiting on 06.
  waiting,

  /// `ready`, `active` (or `expired`): go to 06a.
  confirmed,

  /// `cancelled` or `failed`: go to the failure page.
  failed;

  static OrderPollOutcome of(OrderStatus status) => switch (status) {
    OrderStatus.awaitingPayment || OrderStatus.processing => waiting,
    // An expired order was confirmed earlier; 06a shows it.
    OrderStatus.ready || OrderStatus.active || OrderStatus.expired => confirmed,
    OrderStatus.cancelled || OrderStatus.failed => failed,
  };
}

class OrderPollingController extends Notifier<AsyncValue<Order>> {
  OrderPollingController(this.orderId);

  final int orderId;

  /// The shortest time between two polls.
  static const Duration interval = Duration(seconds: 15);

  bool _visible = false;
  bool _due = true;
  bool _inFlight = false;
  bool _stopped = false;
  Timer? _timer;

  @override
  AsyncValue<Order> build() {
    ref.onDispose(() {
      _stopped = true;
      _timer?.cancel();
    });
    return const AsyncLoading();
  }

  /// Whether polling has ended because the order left 06.
  bool get isFinished {
    final order = state.value;
    return order != null &&
        OrderPollOutcome.of(order.status) != OrderPollOutcome.waiting;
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
    if (_stopped || isFinished || state.hasError) return;
    _timer = Timer(interval, () {
      _due = true;
      if (_visible) unawaited(_fetch());
    });
  }
}

final orderPollingControllerProvider = NotifierProvider.autoDispose
    .family<OrderPollingController, AsyncValue<Order>, int>(
      OrderPollingController.new,
    );
