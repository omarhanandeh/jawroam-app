// What the mock API remembers about orders while the app runs: the orders
// created with `POST /orders`, and the day of the last CliQ order (the daily
// limit, API.md §6.3). Shared by the mock checkout and orders repositories,
// so an order created on 04 can be polled on 06 and listed on 11.1.

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The mock's orders. Forgotten when the app restarts, like the other mock
/// state.
class MockOrderBook {
  MockOrderBook({DateTime Function()? now}) : now = now ?? DateTime.now;

  /// The mock's clock.
  final DateTime Function() now;

  /// The first id given to a created order, after the fixtures' 1201–1211.
  static const int firstId = 1301;

  /// Amman is UTC+3 all year (no DST since 2022).
  static const Duration ammanOffset = Duration(hours: 3);

  final List<Map<String, dynamic>> _created = [];
  final Map<int, int> _polls = {};
  DateTime? _lastCliqDay;

  /// The calendar day in Asia/Amman of [time], which is how
  /// `CliqCheckoutService::hasOrderToday()` counts.
  static DateTime ammanDay(DateTime time) {
    final local = time.toUtc().add(ammanOffset);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// Whether a CliQ order was created today (Amman time).
  bool get hasCliqOrderToday => _lastCliqDay == ammanDay(now());

  /// The id of the last created CliQ order, or `null`.
  int? get lastCliqOrderId =>
      _created.isEmpty ? null : _created.last['id'] as int?;

  /// The id for the next created order.
  int get nextId => firstId + _created.length;

  /// Remembers a created CliQ order's JSON (`Order`, API.md §2.4).
  void add(Map<String, dynamic> order) {
    _created.add(order);
    _lastCliqDay = ammanDay(now());
  }

  /// The created orders as they were created (`awaiting_payment`), newest
  /// first. The orders mock works out their later states from
  /// [pollCount]; don't change the maps.
  List<Map<String, dynamic>> get created => _created.reversed.toList();

  /// How many times `GET /esims/{id}` read the order [id] so far.
  int pollCount(int id) => _polls[id] ?? 0;

  /// Counts one `GET /esims/{id}` of the order [id].
  void countPoll(int id) => _polls[id] = pollCount(id) + 1;

  /// The created order with [id], or `null`.
  Map<String, dynamic>? find(int id) {
    for (final order in _created) {
      if (order['id'] == id) return order;
    }
    return null;
  }
}

/// One [MockOrderBook] for the app.
final mockOrderBookProvider = Provider<MockOrderBook>((ref) => MockOrderBook());
