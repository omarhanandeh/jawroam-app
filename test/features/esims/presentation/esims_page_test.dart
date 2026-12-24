// My orders / شرائحي (11.1, 11.1a): the guest prompt, the order cards and
// their actions by status, pagination, pull to refresh, the empty state and
// the errors, plus golden images compared with Stitch `7444793e` (11.1) and
// `e20ec701` (11.1a).
//
// Active orders have a pulsing dot that never settles, so these tests pump
// for a set time instead of `pumpAndSettle` once the list is on screen.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/core/widgets/order_card.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esims_page.dart';
import 'package:jawroam_app/features/notifications/presentation/unread_count.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// The Turkey flag from Stitch.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  MemorySessionStore signedIn() =>
      MemorySessionStore()..write(StoredSession(token: '7|abc', user: user));

  /// The 11 orders of `esims_list.json` and `esims_list_page2.json`, as the
  /// mock answers them in [languageCode].
  Future<List<Order>> fixtureOrders(
    WidgetTester tester, {
    String languageCode = 'ar',
  }) async {
    rootBundle.clear();
    final fixtures = MockFixtures(languageCode: () => languageCode);
    return (await tester.runAsync(() async {
      final page1 = await fixtures.data('esims_list.json', OrderPage.fromJson);
      final page2 = await fixtures.data(
        'esims_list_page2.json',
        OrderPage.fromJson,
      );
      return [...page1.items, ...page2.items];
    }))!;
  }

  /// Opens `/esims` and lets the list load.
  Future<TestApp> open(
    WidgetTester tester, {
    OrdersRepository? orders,
    bool signedInUser = true,
    bool turkeyFlags = false,
  }) async {
    final app = await pumpTestApp(
      tester,
      store: signedInUser ? signedIn() : null,
      overrides: [
        if (orders != null) ordersRepositoryProvider.overrideWithValue(orders),
      ],
    );
    // After pumpTestApp, which stubs the network images.
    if (turkeyFlags) flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    app.router.go('/esims');
    await settle(tester);
    return app;
  }

  testWidgets('a guest sees the in-tab login prompt, with no redirect', (
    tester,
  ) async {
    final orders = FakeOrdersRepository();
    final app = await open(tester, orders: orders, signedInUser: false);
    expect(app.location, '/esims');
    expect(find.byType(GuestLoginPrompt), findsOneWidget);
    expect(find.text('طلباتي'), findsOneWidget);
    expect(orders.requestedPages, isEmpty);

    await tester.tap(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(app.location, '/auth/login?from=%2Fesims');
  });

  testWidgets('the mock lists the agent order next to the CliQ orders', (
    tester,
  ) async {
    // The real mock repository, through the app's providers.
    await open(tester);
    expect(find.byType(OrderCard), findsWidgets);

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.textContaining('JW-20261207-0020'),
      300,
      scrollable: list,
    );
    await settle(tester);
    final agentCard = find.ancestor(
      of: find.textContaining('JW-20261207-0020'),
      matching: find.byType(OrderCard),
    );
    expect(
      find.descendant(of: agentCard, matching: find.text('عن طريق وكيل')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: agentCard, matching: find.text('تفاصيل الشريحة')),
      findsOneWidget,
      reason: 'the agent order is active',
    );
    // A CliQ order sits right above it.
    expect(find.text('CliQ'), findsWidgets);
  });

  group('signed in', () {
    late List<Order> all;

    setUp(() => all = const []);

    Future<FakeOrdersRepository> fake(
      WidgetTester tester, {
      int pageSize = 5,
    }) async {
      all = await fixtureOrders(tester);
      return FakeOrdersRepository(all, pageSize);
    }

    testWidgets('shows the first page with the actions for each status', (
      tester,
    ) async {
      final orders = await fake(tester, pageSize: 20);
      await open(tester, orders: orders);
      expect(orders.requestedPages, [1]);

      Finder card(String number) => find.ancestor(
        of: find.textContaining(number),
        matching: find.byType(OrderCard),
      );
      Finder inCard(String number, String text) =>
          find.descendant(of: card(number), matching: find.text(text));

      // 1201 awaiting payment → complete payment.
      expect(inCard('JW-20261214-0050', 'كمّل الدفع'), findsOneWidget);
      expect(inCard('JW-20261214-0050', 'تفاصيل الشريحة'), findsNothing);
      // 1202 processing → no action.
      expect(
        find.descendant(
          of: card('JW-20261213-0047'),
          matching: find.byType(OrderCardAction),
        ),
        findsNothing,
      );
      // 1203 ready → eSIM details.
      expect(inCard('JW-20261212-0041', 'تفاصيل الشريحة'), findsOneWidget);
      // No invoice action anywhere (Post-MVP).
      expect(find.textContaining('الفاتورة'), findsNothing);
    });

    testWidgets('the actions and the card open the order details', (
      tester,
    ) async {
      final app = await open(tester, orders: await fake(tester));
      await tester.tap(find.text('كمّل الدفع'));
      await settle(tester);
      expect(top(app), '/esims/1201');

      app.router.pop();
      await settle(tester);
      await tester.tap(find.text('تفاصيل الشريحة').first);
      await settle(tester);
      expect(top(app), '/esims/1203');

      app.router.pop();
      await settle(tester);
      await tester.tap(find.textContaining('JW-20261213-0047'));
      await settle(tester);
      expect(top(app), '/esims/1202');
    });

    testWidgets('has_more drives "load more" as the list scrolls', (
      tester,
    ) async {
      final orders = await fake(tester);
      await open(tester, orders: orders);
      expect(orders.requestedPages, [1]);

      final list = find.byType(Scrollable).first;
      // The last order, 1210, is on page 3.
      await tester.scrollUntilVisible(
        find.textContaining('JW-20261001-0003'),
        300,
        scrollable: list,
      );
      await settle(tester);
      expect(orders.requestedPages, [1, 2, 3]);
      expect(
        find.textContaining('JW-20261207-0020'),
        findsNothing,
        reason: 'scrolled past',
      );

      // No more pages: the footer goes away and nothing else is read.
      await tester.drag(list, const Offset(0, -2000));
      await settle(tester);
      expect(orders.requestedPages, [1, 2, 3]);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.widgetList(find.byType(OrderCard)), isNotEmpty);
    });

    testWidgets('a failed "load more" keeps the list and offers a retry', (
      tester,
    ) async {
      final orders = await fake(tester);
      await open(tester, orders: orders);
      orders.nextListError = const ApiException(errorCode: 'server_error');

      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('ما قدرنا نجيب باقي الطلبات'),
        300,
        scrollable: list,
      );
      await settle(tester);
      expect(orders.requestedPages, [1, 2]);
      expect(find.byType(OrderCard), findsWidgets);

      await tester.tap(find.text('جرّب مرة ثانية'));
      await settle(tester);
      expect(orders.requestedPages.sublist(0, 3), [1, 2, 2]);
      expect(find.text('ما قدرنا نجيب باقي الطلبات'), findsNothing);
    });

    testWidgets('pull to refresh reads the first page again', (tester) async {
      final orders = await fake(tester);
      await open(tester, orders: orders);
      await tester.fling(
        find.byType(OrderCard).first,
        const Offset(0, 400),
        1000,
      );
      await settle(tester, const Duration(seconds: 2));
      expect(orders.requestedPages, [1, 1]);
    });

    group('reads the list again', () {
      void background(WidgetTester tester) {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      }

      void resume(WidgetTester tester) {
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      }

      testWidgets('when the tab is opened again, keeping the cards on screen', (
        tester,
      ) async {
        final orders = await fake(tester);
        final app = await open(tester, orders: orders);
        app.router.go('/store');
        await tester.pumpAndSettle();
        expect(orders.requestedPages, [1]);

        app.router.go('/esims');
        await tester.pump();
        // No skeleton: the cards stay while the list is read.
        expect(find.byType(OrderCard), findsWidgets);
        await settle(tester);
        expect(orders.requestedPages, [1, 1]);
      });

      testWidgets('when its tab is tapped again', (tester) async {
        final orders = await fake(tester);
        await open(tester, orders: orders);
        await tester.tap(find.text('شرائحي').last);
        await settle(tester);
        expect(orders.requestedPages, [1, 1]);
      });

      testWidgets('a new order shows up without a pull to refresh', (
        tester,
      ) async {
        final all = await fixtureOrders(tester);
        final orders = FakeOrdersRepository([...all.skip(1)], 20);
        final app = await open(tester, orders: orders);
        expect(find.textContaining('JW-20261214-0050'), findsNothing);
        app.router.go('/store');
        await tester.pumpAndSettle();

        orders.orders.insert(0, all.first);
        app.router.go('/esims');
        await settle(tester);
        expect(find.textContaining('JW-20261214-0050'), findsOneWidget);
      });

      testWidgets('when the app comes back to the foreground', (tester) async {
        final orders = await fake(tester);
        await open(tester, orders: orders);
        background(tester);
        // Not right away: a system dialog "resumes" the app too.
        resume(tester);
        await settle(tester);
        expect(orders.requestedPages, [1]);

        background(tester);
        await tester.pump(const Duration(minutes: 1));
        resume(tester);
        await settle(tester);
        expect(orders.requestedPages, [1, 1]);
      });

      testWidgets('when the inbox gets a new entry', (tester) async {
        final orders = await fake(tester);
        final app = await pumpTestApp(
          tester,
          store: signedIn(),
          config: const RemoteAppConfig(
            features: FeatureFlags(notificationsInbox: true),
          ),
          overrides: [ordersRepositoryProvider.overrideWithValue(orders)],
        );
        app.router.go('/esims');
        await settle(tester);
        final unread = app.container.read(unreadNotificationsProvider.notifier);
        unread.set(2);
        await settle(tester);
        final before = orders.requestedPages.length;
        // Reading entries lowers the count: nothing new to show.
        unread.set(1);
        await settle(tester);
        expect(orders.requestedPages, hasLength(before));
        unread.set(3);
        await settle(tester);
        expect(orders.requestedPages, hasLength(before + 1));
      });

      testWidgets('a failed read keeps the list, without a toast', (
        tester,
      ) async {
        final orders = await fake(tester);
        final app = await open(tester, orders: orders);
        app.router.go('/store');
        await tester.pumpAndSettle();
        orders.nextListError = const ApiException(errorCode: 'network_error');
        app.router.go('/esims');
        await settle(tester);
        expect(find.byType(OrderCard), findsWidgets);
        expect(find.byType(ErrorView), findsNothing);
        expect(
          find.text('ما قدرنا نحدّث الطلبات، جرّب كمان شوي'),
          findsNothing,
        );
      });

      testWidgets('when an order’s details show another status than its '
          'card', (tester) async {
        final all = await fixtureOrders(tester);
        final orders = FakeOrdersRepository([...all], 20);
        final app = await open(tester, orders: orders);
        expect(all.first.status, OrderStatus.awaitingPayment);
        // An admin approved 1201 meanwhile: it's order 1202's state now.
        final approved = (await tester.runAsync(
          () => MockFixtures().data(
            'esim_processing.json',
            (d) => Order.fromOrderData({
              'order': {...d['order'] as Map<String, dynamic>, 'id': 1201},
            }),
          ),
        ))!;
        orders.orders[0] = approved;
        await tester.tap(find.text('كمّل الدفع'));
        await settle(tester);
        expect(orders.requestedPages, [1, 1]);
        app.router.pop();
        await settle(tester);
        expect(find.text('كمّل الدفع'), findsNothing);
      });
    });

    testWidgets('a failed refresh keeps the list and shows a toast', (
      tester,
    ) async {
      final orders = await fake(tester);
      await open(tester, orders: orders);
      orders.nextListError = const ApiException(errorCode: 'network_error');
      await tester.fling(
        find.byType(OrderCard).first,
        const Offset(0, 400),
        1000,
      );
      await settle(tester, const Duration(seconds: 1));
      expect(
        find.text('ما قدرنا نحدّث الطلبات، جرّب كمان شوي'),
        findsOneWidget,
      );
      expect(find.byType(OrderCard), findsWidgets);
    });

    testWidgets('11.1a: no orders, and "Browse plans" opens the Store', (
      tester,
    ) async {
      final app = await open(tester, orders: FakeOrdersRepository());
      expect(find.text('ما عندك طلبات لسا'), findsOneWidget);
      expect(find.text('أول ما تشتري شريحة، بيطلع طلبك هون'), findsOneWidget);
      await tester.tap(find.text('تصفّح الباقات'));
      await tester.pumpAndSettle();
      expect(app.location, '/store');
    });

    testWidgets('a failed first load shows the error with retry', (
      tester,
    ) async {
      final orders = FakeOrdersRepository()
        ..nextListError = const ApiException(errorCode: 'network_error');
      await open(tester, orders: orders);
      expect(find.byType(ErrorView), findsOneWidget);

      await tester.tap(find.text('جرّب مرة ثانية'));
      await settle(tester);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.text('ما عندك طلبات لسا'), findsOneWidget);
    });

    testWidgets('English is left to right', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      all = await fixtureOrders(tester, languageCode: 'en');
      await open(tester, orders: FakeOrdersRepository(all, 5));
      expect(find.text('My orders'), findsOneWidget);
      expect(find.text('Complete payment'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(EsimsPage))),
        TextDirection.ltr,
      );
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('11.1, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        final all = await fixtureOrders(
          tester,
          languageCode: locale.languageCode,
        );
        useGoldenPhone(tester);
        addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
        await open(
          tester,
          orders: FakeOrdersRepository(all, 20),
          turkeyFlags: true,
        );
        await settle(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(EsimsPage),
          matchesGoldenFile(goldenFile('11.1_orders', locale)),
        );
      });

      testWidgets('11.1a, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(tester, orders: FakeOrdersRepository());
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(EsimsPage),
          matchesGoldenFile(goldenFile('11.1a_orders_empty', locale)),
        );
      });
    }
  });
}

/// The location on top, pushed routes included.
String top(TestApp app) => app.router.state.uri.toString();

/// Pumps frames for [time]: enough for the list to load and a page change
/// to finish, without waiting for the pulsing dots to stop.
Future<void> settle(
  WidgetTester tester, [
  Duration time = const Duration(milliseconds: 600),
]) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < time; t += step) {
    await tester.pump(step);
  }
}
