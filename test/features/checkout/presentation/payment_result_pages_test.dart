// 06a (payment success) and the failure page (TASKS T-3.10).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/order_failed_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_success_page.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/install_polling.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// Answers `get` with [answers] in turn, repeating the last one.
class _FakeOrders implements OrdersRepository {
  _FakeOrders(this.answers);

  final List<Object> answers;
  int calls = 0;

  @override
  Future<Order> get(int id) async {
    calls++;
    final answer = answers[(calls - 1).clamp(0, answers.length - 1)];
    if (answer is Order) return answer;
    throw answer;
  }

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) => throw UnimplementedError();
}

TestApp? _opened;

/// The location on top, including a route opened with `push`.
String _top(TestApp app) {
  final config = app.router.routerDelegate.currentConfiguration;
  final last = config.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.toString()
      : config.uri.toString();
}

/// [testWidgets] that closes the page at the end of the body, so a poll
/// timer is cancelled before the test checks for pending timers.
void _test(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (tester) async {
    _opened = null;
    await body(tester);
    final app = _opened;
    if (app != null) {
      app.router.go('/store');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

void main() {
  late User user;
  late Map<String, Map<String, dynamic>> json;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    MockDelay.duration = Duration.zero;
    final fixtures = MockFixtures();
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
    json = {
      for (final name in [
        'esim_ready',
        'esim_ready_preparing',
        'esim_cancelled',
        'esim_failed',
        'esim_awaiting_payment',
      ])
        name: await fixtures.data(
          '$name.json',
          (d) => d['order'] as Map<String, dynamic>,
        ),
    };
  });

  /// The fixture [name] as order 1201.
  Order order(String name, [Map<String, dynamic> changes = const {}]) =>
      Order.fromJson({...json[name]!, 'id': 1201, ...changes});

  Future<TestApp> open(
    WidgetTester tester,
    String location, {
    OrdersRepository? orders,
    Order? extra,
    String locale = 'ar',
    Override? ordersOverride,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final app = await pumpTestApp(
      tester,
      config: _config,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [
        ordersOverride ?? ordersRepositoryProvider.overrideWithValue(orders!),
      ],
    );
    await app.go('/store');
    unawaited(app.router.push(location, extra: extra));
    _opened = app;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return app;
  }

  group('06a payment success', () {
    const success = '/checkout/success/1201';

    _test('shows the order and the install card (ar)', (tester) async {
      final orders = _FakeOrders([order('esim_ready')]);
      final app = await open(tester, success, orders: orders);
      expect(find.byType(PaymentSuccessPage), findsOneWidget);
      expect(find.text('تم الشراء بنجاح'), findsOneWidget);
      expect(
        find.text('بعتنالك الشريحة وخطوات التثبيت على واتساب'),
        findsOneWidget,
      );
      expect(find.text('طريقة الدفع'), findsOneWidget);
      expect(find.text('رقم الطلب'), findsOneWidget);
      expect(find.textContaining('JW-20261212-0041'), findsOneWidget);
      expect(find.text('تثبيت سريع'), findsOneWidget);
      expect(find.text('عرض رمز QR'), findsOneWidget);
      expect(find.text('رجوع للمتجر'), findsOneWidget);
      expect(_top(app), success);
      // The install data is there: no more reads.
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 1);
    });

    _test('shows the order and the install card (en)', (tester) async {
      final orders = _FakeOrders([order('esim_ready')]);
      await open(tester, success, orders: orders, locale: 'en');
      expect(find.text('Purchase complete'), findsOneWidget);
      expect(
        find.text('We sent you the eSIM and the install steps on WhatsApp'),
        findsOneWidget,
      );
      expect(find.text('Payment method'), findsOneWidget);
      expect(find.text('Order number'), findsOneWidget);
      expect(find.text('Quick install'), findsOneWidget);
      expect(find.text('Show QR code'), findsOneWidget);
      expect(find.text('Back to store'), findsOneWidget);
    });

    _test('an order handed over by 06 is not read again at once', (
      tester,
    ) async {
      final orders = _FakeOrders([order('esim_ready')]);
      await open(tester, success, orders: orders, extra: order('esim_ready'));
      expect(find.text('تم الشراء بنجاح'), findsOneWidget);
      expect(find.text('تثبيت سريع'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 0);
    });

    _test('being prepared: reads every 15 s, then shows the install card', (
      tester,
    ) async {
      final orders = _FakeOrders([
        order('esim_ready_preparing'),
        order('esim_ready_preparing'),
        order('esim_ready'),
      ]);
      final app = await open(tester, success, orders: orders);
      expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
      expect(
        find.text('عم نجهّز شريحتك، ورح نبعتلك ياها على واتساب كمان'),
        findsOneWidget,
      );
      expect(find.text('تثبيت سريع'), findsNothing);
      expect(orders.calls, 1);

      await tester.pump(const Duration(seconds: 14));
      expect(orders.calls, 1);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(orders.calls, 2);
      expect(find.text('عم نجهّز شريحتك'), findsOneWidget);

      await tester.pump(OrderPoller.interval);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(orders.calls, 3);
      expect(find.text('تثبيت سريع'), findsOneWidget);
      expect(
        find.text('بعتنالك الشريحة وخطوات التثبيت على واتساب'),
        findsOneWidget,
      );
      expect(_top(app), success);
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 3);
    });

    _test('being prepared: no reads while the app is in the background', (
      tester,
    ) async {
      final orders = _FakeOrders([order('esim_ready_preparing')]);
      await open(tester, success, orders: orders);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 1);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await tester.pump();
      expect(orders.calls, 2);
    });

    _test('being prepared: no reads while another page covers it', (
      tester,
    ) async {
      final orders = _FakeOrders([order('esim_ready_preparing')]);
      final app = await open(tester, success, orders: orders);
      // Any real page that covers 06a.
      unawaited(app.router.push('/device-check'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 1);
      app.router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(orders.calls, 2);
    });

    for (final (status, route) in [
      ('awaiting_payment', '/checkout/pending/1201'),
      ('processing', '/checkout/pending/1201'),
      ('cancelled', '/checkout/failed/1201'),
    ]) {
      _test('a $status order moves to $route', (tester) async {
        final orders = _FakeOrders([
          order('esim_awaiting_payment', {'status': status}),
        ]);
        final app = await open(tester, success, orders: orders);
        await tester.pump(const Duration(milliseconds: 500));
        expect(_top(app), route);
        expect(find.byType(PaymentSuccessPage), findsNothing);
      });
    }

    _test('a failed read shows retry', (tester) async {
      final orders = _FakeOrders([
        ApiException(statusCode: 500, errorCode: 'server_error'),
        order('esim_ready'),
      ]);
      await open(tester, success, orders: orders);
      expect(find.text('جرّب مرة ثانية'), findsOneWidget);
      await tester.tap(find.text('جرّب مرة ثانية'));
      await tester.pump();
      await tester.pump();
      expect(find.text('تثبيت سريع'), findsOneWidget);
    });

    _test('back to store and close go to the Store', (tester) async {
      final orders = _FakeOrders([order('esim_ready')]);
      final app = await open(tester, success, orders: orders);
      await tester.ensureVisible(find.text('رجوع للمتجر'));
      await tester.tap(find.text('رجوع للمتجر'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_top(app), '/store');
    });

    _test('the mock progression: 06, then being prepared, then the '
        'install card on 06a', (tester) async {
      final app = await open(
        tester,
        '/checkout/pending/1201',
        locale: 'en',
        ordersOverride: ordersRepositoryProvider.overrideWith(
          (ref) => MockOrdersRepository(
            ref.watch(mockFixturesProvider),
            ref.watch(mockOrderBookProvider),
            signedInPhone: () => ref.read(sessionProvider).user?.phone,
            progression: const MockOrderProgression(
              callsPerStep: 1,
              includeFixtures: true,
            ),
          ),
        ),
      );
      // The mock reads its fixtures from the asset bundle, which needs real
      // time to answer, sometimes more than once per read.
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
      }

      Future<void> poll() async {
        await tester.pump(OrderPoller.interval);
        await settle();
        await tester.pump(const Duration(milliseconds: 500));
        await settle();
      }

      await settle();
      expect(find.byType(PaymentPendingPage), findsOneWidget);
      await poll(); // processing
      expect(find.byType(PaymentPendingPage), findsOneWidget);
      await poll(); // ready, being prepared
      expect(_top(app), '/checkout/success/1201');
      expect(find.text('We’re preparing your eSIM'), findsOneWidget);
      expect(find.text('Quick install'), findsNothing);
      await poll(); // ready, install data
      expect(_top(app), '/checkout/success/1201');
      expect(find.text('Quick install'), findsOneWidget);
      expect(find.text('Turkey'), findsWidgets);
    });

    test('installBeingPrepared', () {
      expect(installBeingPrepared(order('esim_ready_preparing')), isTrue);
      expect(installBeingPrepared(order('esim_ready')), isFalse);
      expect(installBeingPrepared(order('esim_awaiting_payment')), isFalse);
    });
  });

  group('failure page', () {
    const failed = '/checkout/failed/1201';

    _test('rejected CliQ transfer (ar)', (tester) async {
      final orders = _FakeOrders([order('esim_cancelled')]);
      final app = await open(tester, failed, orders: orders);
      expect(find.byType(OrderFailedPage), findsOneWidget);
      expect(find.text('انلغى طلبك'), findsOneWidget);
      expect(
        find.text(
          'ما وصلنا التحويل، فلغينا الطلب. إذا حوّلت المبلغ، احكي معنا '
          'على واتساب.',
        ),
        findsOneWidget,
      );
      expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
      expect(find.text('رجوع للمتجر'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 1);
      expect(_top(app), failed);
    });

    _test('other cancellation (en)', (tester) async {
      final orders = _FakeOrders([
        order('esim_cancelled', {'cancel_reason': 'expired'}),
      ]);
      await open(tester, failed, orders: orders, locale: 'en');
      expect(find.text('Your order was cancelled'), findsOneWidget);
      expect(
        find.text(
          'The order was cancelled. If you have any questions, talk to us '
          'on WhatsApp.',
        ),
        findsOneWidget,
      );
      expect(find.text('A problem with this order?'), findsOneWidget);
    });

    _test('failed (en)', (tester) async {
      final orders = _FakeOrders([order('esim_failed')]);
      await open(tester, failed, orders: orders, locale: 'en');
      expect(find.text('We couldn’t prepare your eSIM'), findsOneWidget);
      expect(find.textContaining('Something went wrong'), findsOneWidget);
    });

    _test('an order handed over is not read again', (tester) async {
      final orders = _FakeOrders([order('esim_failed')]);
      await open(tester, failed, orders: orders, extra: order('esim_failed'));
      expect(find.text('ما قدرنا نجهّز شريحتك'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      expect(orders.calls, 0);
    });

    _test('the support row sends the order number', (tester) async {
      final orders = _FakeOrders([order('esim_cancelled')]);
      await open(tester, failed, orders: orders);
      final card = tester.widget<WhatsAppSupportCard>(
        find.byType(WhatsAppSupportCard),
      );
      expect(card.message, 'مرحبا، عندي سؤال عن طلب رقم JW-20261005-0007.');
      expect(find.text('رح نبعت رقم الطلب مع رسالتك'), findsOneWidget);
    });

    test('titles and reasons', () {
      final t = lookupAppLocalizations(const Locale('en'));
      expect(OrderFailedPage.titleFor(t, null), t.orderFailedGenericTitle);
      expect(OrderFailedPage.reasonFor(t, null), isNull);
      final expired = order('esim_ready', {'status': 'expired'});
      expect(OrderFailedPage.titleFor(t, expired), t.orderFailedGenericTitle);
      expect(OrderFailedPage.reasonFor(t, expired), t.orderFailedGenericReason);
      expect(
        OrderFailedPage.reasonFor(t, order('esim_cancelled')),
        t.orderRejectedReason,
      );
    });
  });
}
