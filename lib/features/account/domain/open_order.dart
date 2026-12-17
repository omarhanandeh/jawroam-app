// The account error codes, and the open orders that block deletion
// (API.md §5).

import '../../../core/models/json_read.dart';
import '../../../core/models/order_status.dart';
import '../../../core/network/api_exception.dart';

/// The account error codes the app branches on (API.md §5). `email_taken`
/// and `too_many_attempts` are in `AuthErrorCode`.
abstract final class AccountErrorCode {
  static const String wrongPassword = 'wrong_password';
  static const String passwordUnchanged = 'password_unchanged';
  static const String accountHasOpenOrders = 'account_has_open_orders';
}

/// An order that keeps the account from being deleted: one item of
/// `data.open_orders` on 409 `account_has_open_orders` (API.md §5.4).
class OpenOrder {
  const OpenOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
  });

  /// `null` when [json] has no `id` or `order_number`.
  static OpenOrder? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final id = readInt(map?['id']);
    final number = readNonEmptyString(map?['order_number']);
    if (id == null || number == null) return null;
    return OpenOrder(
      id: id,
      orderNumber: number,
      status: OrderStatus.tryParse(map?['status']),
    );
  }

  final int id;
  final String orderNumber;

  /// `null` for a status the app doesn't know.
  final OrderStatus? status;

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_number': orderNumber,
    'status': status?.wire,
  };

  @override
  bool operator ==(Object other) =>
      other is OpenOrder &&
      other.id == id &&
      other.orderNumber == orderNumber &&
      other.status == status;

  @override
  int get hashCode => Object.hash(id, orderNumber, status);

  @override
  String toString() => 'OpenOrder($id, $orderNumber)';
}

extension OpenOrdersApiException on ApiException {
  /// `data.open_orders` on `account_has_open_orders`; empty otherwise.
  /// Rows without an id or order number are skipped.
  List<OpenOrder> get openOrders {
    final list = data?['open_orders'];
    if (list is! List) return const [];
    return [for (final item in list) ?OpenOrder.fromJsonOrNull(item)];
  }
}
