// An order's app status (API.md §2.4), worked out on the server.

/// The `status` of an `Order`.
enum OrderStatus {
  awaitingPayment('awaiting_payment'),
  processing('processing'),
  ready('ready'),
  active('active'),
  expired('expired'),
  cancelled('cancelled'),
  failed('failed');

  const OrderStatus(this.wire);

  /// The value the API sends.
  final String wire;

  /// The status for [value], or `null` when it's missing or unknown.
  static OrderStatus? tryParse(Object? value) {
    for (final status in values) {
      if (status.wire == value) return status;
    }
    return null;
  }
}
