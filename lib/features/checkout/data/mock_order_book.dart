// What the mock API remembers about orders while the app runs: the orders
// created with `POST /orders`, with what the daily limit (API.md §6.3) and the
// repeated-request rules (§6.2) need to know about them. Shared by the mock checkout and orders repositories,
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

  /// CliQ orders per customer per day: the admin setting's default.
  static const int dailyLimit = 2;

  /// How long an open order answers a repeat of the same purchase.
  static const Duration repeatWindow = Duration(minutes: 10);

  /// How long an `Idempotency-Key` stands for its order.
  static const Duration keyLifetime = Duration(hours: 24);

  final List<Map<String, dynamic>> _created = [];
  final Map<int, _Purchase> _purchases = {};
  final Map<String, ({int orderId, DateTime at})> _keys = {};
  final Map<int, int> _polls = {};

  /// The calendar day in Asia/Amman of [time], which is how
  /// `CliqCheckoutService::hasOrderToday()` counts.
  static DateTime ammanDay(DateTime time) {
    final local = time.toUtc().add(ammanOffset);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// Whether a CliQ order was created today (Amman time).
  bool get hasCliqOrderToday => cliqOrdersToday.isNotEmpty;

  /// Whether today's CliQ orders used up [dailyLimit].
  bool get reachedDailyLimit => cliqOrdersToday.length >= dailyLimit;

  /// The ids of the CliQ orders created today (Amman time), newest first.
  List<int> get cliqOrdersToday {
    final today = ammanDay(now());
    return [
      for (final MapEntry(key: id, value: purchase)
          in _purchases.entries.toList().reversed)
        if (ammanDay(purchase.at) == today) id,
    ];
  }

  /// The order that [key] already stands for, or `null`.
  int? orderForKey(String key) {
    final used = _keys[key];
    if (used == null || now().difference(used.at) >= keyLifetime) return null;
    return used.orderId;
  }

  /// Makes [key] stand for the order [orderId] from now on.
  void useKey(String key, int orderId) =>
      _keys[key] = (orderId: orderId, at: now());

  /// The orders for the same offer created within [repeatWindow], newest
  /// first. [days] is only given for a per-day unlimited package, where each
  /// period is its own offer.
  List<int> recentOrdersFor(int packageId, int? days) => [
    for (final MapEntry(key: id, value: purchase)
        in _purchases.entries.toList().reversed)
      if (purchase.packageId == packageId &&
          purchase.days == days &&
          now().difference(purchase.at) < repeatWindow)
        id,
  ];

  /// The id for the next created order.
  int get nextId => firstId + _created.length;

  /// Remembers a created CliQ order's JSON (`Order`, API.md §2.4), bought as
  /// [packageId] and [days] (see [recentOrdersFor]).
  void add(Map<String, dynamic> order, {int? packageId, int? days}) {
    _created.add(order);
    _purchases[order['id'] as int] = _Purchase(packageId, days, now());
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

/// What was bought, and when.
class _Purchase {
  const _Purchase(this.packageId, this.days, this.at);

  final int? packageId;
  final int? days;
  final DateTime at;
}

/// One [MockOrderBook] for the app.
final mockOrderBookProvider = Provider<MockOrderBook>((ref) => MockOrderBook());
