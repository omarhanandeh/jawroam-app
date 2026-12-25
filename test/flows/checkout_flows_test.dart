// T-R.2 flows on the mock API, from the Store:
//
// - the CliQ checkout: package → 04 → "ادفع الآن" → the transfer details →
//   "إتمام الطلب" → 06, polling → 06a (or the failure page), and the daily
//   limit on the next checkout;
// - the promo code: apply → applied, apply → each reason, and a coupon
//   refused by "ادفع الآن".

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/copy_row.dart';
import 'package:jawroam_app/core/widgets/order_card.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/core/widgets/sticky_cta_bar.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_errors.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/checkout/presentation/order_failed_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_success_page.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/promo_code_row.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/checkout_sections.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/install_polling.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'flow_helpers.dart';

/// The mock orders, moving a created order one step per read.
Override _progression(MockOrderOutcome outcome) =>
    ordersRepositoryProvider.overrideWith(
      (ref) => MockOrdersRepository(
        ref.watch(mockFixturesProvider),
        ref.watch(mockOrderBookProvider),
        signedInPhone: () => ref.read(sessionProvider).user?.phone,
        progression: MockOrderProgression(callsPerStep: 1, outcome: outcome),
      ),
    );

Finder get _promoField => find.descendant(
  of: find.byType(PromoCodeRow),
  matching: find.byType(TextField),
);

AppButton _cta(WidgetTester tester) => tester.widget<AppButton>(
  find.descendant(
    of: find.byType(StickyCtaBar),
    matching: find.byType(AppButton),
  ),
);

String _total(WidgetTester tester) =>
    tester.widget<StickyCtaBar>(find.byType(StickyCtaBar)).total!.toString();

EsimConfirmCheckbox _esimBox(WidgetTester tester) =>
    tester.widget<EsimConfirmCheckbox>(find.byType(EsimConfirmCheckbox));

PromoCodeRow _promo(WidgetTester tester) =>
    tester.widget<PromoCodeRow>(find.byType(PromoCodeRow));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Signed in, on the Store.
  Future<TestApp> openStore(
    WidgetTester tester, {
    MockOrderOutcome outcome = MockOrderOutcome.ready,
  }) async {
    usePhoneScreen(tester);
    final user = await fixtureUser(tester);
    final app = await pumpTestApp(
      tester,
      store: signedInStore(user),
      overrides: [_progression(outcome)],
    );
    await settle(tester);
    return app;
  }

  /// Store → تركيا → the 3 GB / 15 days package → 04.
  Future<void> openCheckout(WidgetTester tester, TestApp app) async {
    await goTo(app, '/store');
    await tapAndSettle(tester, find.text('تركيا').first);
    expect(top(app), '/store/country/turkey');
    await tapAndSettle(tester, find.byKey(const ValueKey('302')));
    await tapAndSettle(tester, find.textContaining('متابعة •'));
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(top(app), '/checkout?package_id=302&days=15&slug=turkey');

    // The test phone isn't in the device list: "جهازي بيدعم eSIM" starts
    // unticked ("ادفع الآن" would ask in a sheet first).
    expect(_esimBox(tester).value, isFalse);
    await tapAndSettle(tester, find.text('جهازي بيدعم eSIM *'));
    expect(_esimBox(tester).value, isTrue);
  }

  Future<void> poll(WidgetTester tester) async {
    await tester.pump(OrderPoller.interval);
    await settle(tester);
  }

  group('CliQ checkout', () {
    testWidgets('pay → transfer details → 06 → polls → 06a with install', (
      tester,
    ) async {
      final app = await openStore(tester);
      await openCheckout(tester, app);

      final cliq = tester.widget<SelectableOptionCard>(
        find.byType(SelectableOptionCard),
      );
      expect(cliq.enabled, isTrue);
      expect(_cta(tester).label, 'ادفع الآن');
      expect(_cta(tester).onPressed, isNotNull, reason: 'box ticked');

      // Pay now: the order is created and the card shows what to transfer.
      await tapAndSettle(tester, button('ادفع الآن'));
      expect(_cta(tester).label, 'إتمام الطلب');
      final rows = tester
          .widgetList<CopyRow>(find.byType(CopyRow))
          .map((r) => r.label)
          .toList();
      expect(rows, ['اسم المستخدم (CliQ Alias)', 'المبلغ', 'رقم المرجع']);
      expect(find.text('JAWROAM'), findsOneWidget);
      final book = app.container.read(mockOrderBookProvider);
      expect(book.hasCliqOrderToday, isTrue);

      // Complete order: 06, waiting for the admin.
      await tapAndSettle(tester, button('إتمام الطلب'));
      expect(find.byType(PaymentPendingPage), findsOneWidget);
      final pending = top(app);
      expect(pending, startsWith('/checkout/pending/'));
      final id = pending.split('/').last;

      await poll(tester); // processing: still 06
      expect(top(app), pending);
      expect(find.byType(PaymentPendingPage), findsOneWidget);

      await poll(tester); // ready, being prepared: 06a
      expect(top(app), '/checkout/success/$id');
      expect(find.byType(PaymentSuccessPage), findsOneWidget);
      expect(find.text('عم نجهّز شريحتك'), findsOneWidget);

      await poll(tester); // the install data
      expect(find.text('تثبيت سريع'), findsOneWidget);

      // The new order is first on شرائحي.
      await goTo(app, '/esims');
      await settle(tester);
      final first = tester.widget<OrderCard>(find.byType(OrderCard).first);
      expect(first.order.id, int.parse(id));

      // A second CliQ order today reaches the mock's daily limit: the next
      // checkout can't pay.
      await openCheckout(tester, app);
      await tapAndSettle(tester, button('ادفع الآن'));
      expect(book.created, hasLength(2));
      expect(book.reachedDailyLimit, isTrue);
      await goTo(app, '/store');
      await settle(tester);
      await openCheckout(tester, app);
      final blocked = tester.widget<SelectableOptionCard>(
        find.byType(SelectableOptionCard),
      );
      expect(blocked.enabled, isFalse);
      expect(
        blocked.subtitle,
        'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.',
      );
      expect(_cta(tester).onPressed, isNull);
      await leave(app);
    });

    testWidgets('a rejected transfer ends on the failure page', (tester) async {
      final app = await openStore(tester, outcome: MockOrderOutcome.rejected);
      await openCheckout(tester, app);
      await tapAndSettle(tester, button('ادفع الآن'));
      await tapAndSettle(tester, button('إتمام الطلب'));
      final id = top(app).split('/').last;

      await poll(tester);
      expect(top(app), '/checkout/failed/$id');
      expect(find.byType(OrderFailedPage), findsOneWidget);
      expect(find.text('انلغى طلبك'), findsOneWidget);
      await leave(app);
    });
  });

  group('promo code', () {
    Future<void> apply(WidgetTester tester, String code) async {
      if (_promoField.evaluate().isEmpty) {
        await tapAndSettle(tester, find.text('عندك كود خصم؟'));
      }
      await tester.enterText(_promoField, code);
      await tester.pump();
      await tapAndSettle(tester, find.text('تطبيق'));
    }

    testWidgets('apply → applied, and the order carries the coupon', (
      tester,
    ) async {
      final app = await openStore(tester);
      await openCheckout(tester, app);
      final before = _total(tester);

      await apply(tester, 'save10');
      expect(_promo(tester).appliedCode, 'SAVE10');
      expect(find.text('خصم الكود'), findsOneWidget);
      expect(_total(tester), isNot(before));
      final discounted = _total(tester);

      await tapAndSettle(tester, button('ادفع الآن'));
      expect(_cta(tester).label, 'إتمام الطلب');
      final book = app.container.read(mockOrderBookProvider);
      final order = book.created.first;
      expect((order['discount'] as Map)['coupon_code'], 'SAVE10');
      expect(_total(tester), discounted);
      await leave(app);
    });

    testWidgets('apply → each reason shows its message, and nothing applies', (
      tester,
    ) async {
      final t = lookupAppLocalizations(const Locale('ar'));
      final app = await openStore(tester);
      await openCheckout(tester, app);
      final before = _total(tester);

      for (final MapEntry(key: code, value: wire)
          in MockCheckoutRepository.couponReasons.entries) {
        await apply(tester, code);
        final reason = CouponReason.tryParse(wire)!;
        expect(_promo(tester).appliedCode, isNull, reason: code);
        expect(_promo(tester).reason, reason, reason: code);
        expect(
          find.text(couponReasonMessage(t, reason)),
          findsOneWidget,
          reason: code,
        );
        expect(find.text('خصم الكود'), findsNothing, reason: code);
        expect(_total(tester), before, reason: code);
      }

      // Pay now sends no code that wasn't applied.
      await tapAndSettle(tester, button('ادفع الآن'));
      final book = app.container.read(mockOrderBookProvider);
      final discount = book.created.first['discount'] as Map?;
      expect(discount?['coupon_code'], isNull);
      await leave(app);
    });

    testWidgets('a coupon refused by "ادفع الآن": dropped, then pay without', (
      tester,
    ) async {
      final app = await openStore(tester);
      await openCheckout(tester, app);
      final before = _total(tester);

      // LASTUSE applies, but its last use is gone when the order is made.
      await apply(tester, 'LASTUSE');
      expect(_promo(tester).appliedCode, 'LASTUSE');
      await tapAndSettle(tester, button('ادفع الآن'));

      expect(_promo(tester).appliedCode, isNull);
      expect(
        find.text('هالكود خلص، انستخدم لآخر مرة. بتقدر تكمّل بدونه.'),
        findsOneWidget,
      );
      expect(_total(tester), before);
      expect(_cta(tester).label, 'ادفع الآن');
      final book = app.container.read(mockOrderBookProvider);
      expect(book.hasCliqOrderToday, isFalse, reason: 'no order yet');

      await tapAndSettle(tester, button('ادفع الآن'));
      expect(_cta(tester).label, 'إتمام الطلب');
      expect(book.hasCliqOrderToday, isTrue);
      await leave(app);
    });
  });
}
