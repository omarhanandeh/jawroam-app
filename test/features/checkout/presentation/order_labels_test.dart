import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/order_labels.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

void main() {
  test('payment method labels', () async {
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));

    expect(
      orderPaymentMethodLabel(ar, OrderPaymentMethod.agent),
      'عن طريق وكيل',
    );
    expect(
      orderPaymentMethodLabel(en, OrderPaymentMethod.agent),
      'Via an agent',
    );
    expect(orderPaymentMethodLabel(en, OrderPaymentMethod.cliq), 'CliQ');
    expect(orderPaymentMethodLabel(en, OrderPaymentMethod.card), 'Card');
    expect(orderPaymentMethodLabel(ar, OrderPaymentMethod.card), 'بطاقة');
    expect(
      orderPaymentMethodLabel(en, OrderPaymentMethod.other),
      'Other method',
    );
    expect(
      orderPaymentMethodLabel(ar, OrderPaymentMethod.other),
      'طريقة دفع ثانية',
    );
  });
}
