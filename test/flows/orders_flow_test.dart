// T-R.2 flow: شرائحي → order details, for an order in each state, on the
// mock API; and an order still being prepared turning into the install
// card while the page is open.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/esims/presentation/install_polling.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/active_section.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/pending_section.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/ready_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'flow_helpers.dart';

/// What each fixture order shows on 11.1.1.
/// `status` is the chip on the status card; 11.1.1b has none.
typedef _Expected = ({int id, String number, Type section, String? status});

const List<_Expected> _orders = [
  (
    id: 1201,
    number: 'JW-20261214-0050',
    section: PendingSection,
    status: 'بانتظار الدفع',
  ),
  (
    id: 1202,
    number: 'JW-20261213-0047',
    section: PendingSection,
    status: 'قيد التجهيز',
  ),
  (id: 1203, number: 'JW-20261212-0041', section: ReadySection, status: null),
  (
    id: 1205,
    number: 'JW-20261210-0033',
    section: ActiveSection,
    status: 'نشطة',
  ),
  (
    id: 1206,
    number: 'JW-20261209-0029',
    section: ActiveSection,
    status: 'نشطة',
  ),
  (
    id: 1207,
    number: 'JW-20261208-0024',
    section: ActiveSection,
    status: 'نشطة',
  ),
  (
    id: 1212,
    number: 'JW-20261207-0020',
    section: ActiveSection,
    status: 'نشطة',
  ),
  (
    id: 1208,
    number: 'JW-20261020-0011',
    section: ActiveSection,
    status: 'منتهية',
  ),
  (
    id: 1209,
    number: 'JW-20261005-0007',
    section: PendingSection,
    status: 'ملغاة',
  ),
  (
    id: 1210,
    number: 'JW-20261001-0003',
    section: PendingSection,
    status: 'فشلت',
  ),
];

void main() {
  late User user;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> openEsims(WidgetTester tester) async {
    usePhoneScreen(tester);
    user = await fixtureUser(tester);
    final app = await pumpTestApp(tester, store: signedInStore(user));
    await tapAndSettle(tester, find.text('شرائحي'));
    expect(app.location, '/esims');
    return app;
  }

  /// Scrolls the list to the card with [number] and taps it.
  Future<void> openCard(WidgetTester tester, String number) async {
    final card = find.textContaining(number);
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tapAndSettle(tester, card);
  }

  testWidgets('list → details in each state, and back to the list', (
    tester,
  ) async {
    final app = await openEsims(tester);
    for (final order in _orders) {
      await openCard(tester, order.number);
      final reason = '${order.id}';
      expect(top(app), '/esims/${order.id}', reason: reason);
      expect(find.byType(EsimDetailsPage), findsOneWidget, reason: reason);
      expect(find.text('#${order.number}'), findsOneWidget, reason: reason);
      expect(find.byType(order.section), findsOneWidget, reason: reason);
      if (order.status case final status?) {
        expect(
          find.descendant(
            of: find.byType(EsimDetailsPage),
            matching: find.text(status),
          ),
          findsWidgets,
          reason: reason,
        );
      }
      // Only an order waiting for its transfer offers to pay.
      expect(
        find.text('كمّل الدفع'),
        order.id == 1201 ? findsOneWidget : findsNothing,
        reason: reason,
      );

      app.router.pop();
      await settle(tester);
      expect(top(app), '/esims', reason: reason);
    }
  });

  testWidgets('ready, being prepared → the install card arrives', (
    tester,
  ) async {
    final app = await openEsims(tester);
    await openCard(tester, 'JW-20261211-0038');
    expect(top(app), '/esims/1204');
    expect(find.byType(ReadySection), findsOneWidget);
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    expect(find.text('تثبيت سريع'), findsNothing);

    // The page polls while it's open. The mock delivers after
    // MockOrderProgression.standard's 2 reads past the first: the 2nd poll.
    await tester.pump(OrderPoller.interval);
    await settle(tester);
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    await tester.pump(OrderPoller.interval);
    await settle(tester);
    expect(find.text('عم نجهّز شريحتك'), findsNothing);
    expect(find.text('تثبيت سريع'), findsOneWidget);
    expect(find.text('أو امسح الرمز'), findsOneWidget);
    expect(find.text('خطوات التثبيت'), findsOneWidget);

    await leave(app);
  });
}
