// Labels for order fields (API.md §2.4), shared by the order screens.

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
