// Polls `GET /esims/{id}` for an order waiting for an admin (06; TASKS
// T-3.9), at most every 15 seconds and only while the page is visible
// (API.md §6.5). The mechanics are the shared [OrderPoller]
// (`install_polling.dart`).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../esims/presentation/install_polling.dart';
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

/// The poller of 06: reads the order until it leaves `awaiting_payment` /
/// `processing`.
class OrderPollingController extends OrderPoller {
  OrderPollingController(super.orderId);

  /// The shortest time between two polls.
  static const Duration interval = OrderPoller.interval;

  @override
  bool keepPolling(Order order) =>
      OrderPollOutcome.of(order.status) == OrderPollOutcome.waiting;
}

final orderPollingControllerProvider = NotifierProvider.autoDispose
    .family<OrderPollingController, AsyncValue<Order>, int>(
      OrderPollingController.new,
    );
