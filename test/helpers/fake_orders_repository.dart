// An [OrdersRepository] for tests that answers from a fixed list of orders.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';

/// [orders] in pages of [pageSize], filtered by status. `get` finds an order
/// by id, or throws 404 `order_not_found`. With no orders, the list is
/// empty (11.1a): handy for route tests, as active orders pulse forever and
/// never let `pumpAndSettle` finish.
class FakeOrdersRepository implements OrdersRepository {
  FakeOrdersRepository([this.orders = const [], this.pageSize = 20]);

  /// A growable list can be changed between calls.
  final List<Order> orders;
  final int pageSize;

  /// The pages asked for, in order.
  final List<int> requestedPages = [];

  /// Thrown by the next `list` call, then cleared.
  Object? nextListError;

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) async {
    requestedPages.add(page);
    final error = nextListError;
    if (error != null) {
      nextListError = null;
      throw error;
    }
    final matching = [
      for (final o in orders)
        if (status == null || o.status == status) o,
    ];
    final start = (page - 1) * pageSize;
    final items = start >= matching.length
        ? <Order>[]
        : matching.sublist(start, (start + pageSize).clamp(0, matching.length));
    return OrderPage(
      items: items,
      pagination: Pagination(
        page: page,
        perPage: pageSize,
        total: matching.length,
        hasMore: start + pageSize < matching.length,
      ),
    );
  }

  @override
  Future<Order> get(int id) async {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    throw const ApiException(
      statusCode: 404,
      errorCode: 'order_not_found',
      message: 'order_not_found',
    );
  }
}

/// Overrides that give the app an empty orders list, for flows that end on
/// the شرائحي tab but don't test it.
final List<Override> noOrdersOverrides = [
  ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
];
