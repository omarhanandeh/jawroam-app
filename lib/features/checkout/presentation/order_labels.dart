// Labels and icons for order fields (API.md §2.4), shared by the order
// screens.

import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/order.dart';

/// "CliQ", "بطاقة" / "Card", "عن طريق وكيل" / "Via an agent", or the
/// "other method" label for a value this app doesn't know.
String orderPaymentMethodLabel(AppLocalizations t, OrderPaymentMethod method) =>
    switch (method) {
      OrderPaymentMethod.cliq => t.orderPaymentCliq,
      OrderPaymentMethod.card => t.orderPaymentCard,
      OrderPaymentMethod.agent => t.orderPaymentAgent,
      OrderPaymentMethod.other => t.orderPaymentOther,
    };

/// The icon beside the payment method: `account_balance` for CliQ and
/// `credit_card` for cards, as in Stitch 11.1.
IconData orderPaymentMethodIcon(OrderPaymentMethod method) => switch (method) {
  OrderPaymentMethod.cliq => Symbols.account_balance,
  OrderPaymentMethod.card => Symbols.credit_card,
  OrderPaymentMethod.agent => Symbols.support_agent,
  OrderPaymentMethod.other => Symbols.payments,
};
