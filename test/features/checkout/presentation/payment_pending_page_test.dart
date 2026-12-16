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
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/order_polling_controller.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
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

const _pending = '/checkout/pending/1201';

TestApp? _opened;

/// The location on top, including a route opened with `push`.
String _top(TestApp app) {
  final config = app.router.routerDelegate.currentConfiguration;
  final last = config.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.toString()
      : config.uri.toString();
}

/// [testWidgets] that closes the page at the end of the body, so its poll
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
  late Map<String, dynamic> orderJson;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fixtures = MockFixtures();
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
    orderJson = await fixtures.data(
      'esim_awaiting_payment.json',
      (d) => d['order'] as Map<String, dynamic>,
    );
  });

  Order order(String status) =>
      Order.fromJson({...orderJson, 'status': status});

  Future<TestApp> open(
    WidgetTester tester,
    OrdersRepository? orders, {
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
    unawaited(app.router.push(_pending));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    _opened = app;
    return app;
  }

  _test('shows the received order with the WhatsApp phone', (tester) async {
    final orders = _FakeOrders([order('awaiting_payment')]);
    await open(tester, orders);

    expect(find.byType(PaymentPendingPage), findsOneWidget);
    expect(find.text('استلمنا طلبك'), findsOneWidget);
    expect(find.text('رح نأكد طلبك أول ما يوصلنا التحويل.'), findsOneWidget);
    expect(find.textContaining('أقل من دقيقة'), findsNothing);
    expect(find.text('+962 79 123 4567'), findsOneWidget);
    expect(find.text('#${orderJson['order_number']}'), findsOneWidget);
    expect(find.text('بانتظار التأكيد'), findsOneWidget);
    expect(find.text('متابعة الطلب'), findsOneWidget);
    expect(find.text('حوّلت وما وصلتني الشريحة؟'), findsOneWidget);
    expect(find.text('رجوع للمتجر'), findsOneWidget);
  });

  _test('English', (tester) async {
    await open(tester, _FakeOrders([order('awaiting_payment')]), locale: 'en');
    expect(find.text('We received your order'), findsOneWidget);
    expect(
      find.text('We’ll confirm your order as soon as we receive the transfer.'),
      findsOneWidget,
    );
    expect(find.text('Awaiting confirmation'), findsOneWidget);
  });

  _test('polls at most every 15 seconds', (tester) async {
    final orders = _FakeOrders([order('awaiting_payment')]);
    await open(tester, orders);
    expect(orders.calls, 1);
    await tester.pump(const Duration(seconds: 14));
    expect(orders.calls, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(orders.calls, 2);
    await tester.pump(OrderPollingController.interval);
    expect(orders.calls, 3);
  });

  _test('stops while covered by another page, resumes when back', (
    tester,
  ) async {
    final orders = _FakeOrders([order('awaiting_payment')]);
    final app = await open(tester, orders);
    expect(orders.calls, 1);

    unawaited(app.router.push('/legal/terms'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 45));
    expect(orders.calls, 1);

    app.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(orders.calls, 2, reason: 'a poll fell due while hidden');
  });

  _test('stops while the app is in the background', (tester) async {
    final orders = _FakeOrders([order('awaiting_payment')]);
    await open(tester, orders);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 40));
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

  _test('stops when the user leaves the page', (tester) async {
    final orders = _FakeOrders([order('awaiting_payment')]);
    final app = await open(tester, orders);
    await tester.ensureVisible(find.text('رجوع للمتجر'));
    await tester.tap(find.text('رجوع للمتجر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_top(app), '/store');
    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 1);
  });

  for (final (status, route) in [
    ('ready', '/checkout/success/1201'),
    ('active', '/checkout/success/1201'),
    ('cancelled', '/checkout/failed/1201'),
    ('failed', '/checkout/failed/1201'),
  ]) {
    _test('$status leads to $route', (tester) async {
      final orders = _FakeOrders([order('awaiting_payment'), order(status)]);
      final app = await open(tester, orders);
      await tester.pump(OrderPollingController.interval);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_top(app), route);
      expect(find.byType(PaymentPendingPage), findsNothing);
      // 06 stopped, and the next page took the order it read instead of
      // reading it again at once.
      await tester.pump(const Duration(seconds: 10));
      expect(orders.calls, 2);
    });
  }

  _test('processing stays on 06 with its own chip', (tester) async {
    final orders = _FakeOrders([order('processing')]);
    final app = await open(tester, orders);
    expect(_top(app), _pending);
    expect(find.text('بانتظار التأكيد'), findsNothing);
  });

  _test('a failed first read shows retry; a failed poll keeps the '
      'order', (tester) async {
    final error = ApiException(
      statusCode: 500,
      errorCode: ApiErrorCode.serverError,
      message: 'x',
    );
    final orders = _FakeOrders([error, order('awaiting_payment'), error]);
    await open(tester, orders);
    expect(find.text('ما قدرنا نجيب تفاصيل الطلب.'), findsOneWidget);
    await tester.tap(find.text('جرّب مرة ثانية'));
    await tester.pump();
    await tester.pump();
    expect(find.text('بانتظار التأكيد'), findsOneWidget);

    await tester.pump(OrderPollingController.interval);
    await tester.pump();
    expect(orders.calls, 3);
    expect(find.text('بانتظار التأكيد'), findsOneWidget);
  });

  group('mock progression', () {
    Future<TestApp> openMock(WidgetTester tester, MockOrderOutcome outcome) =>
        open(
          tester,
          null,
          ordersOverride: ordersRepositoryProvider.overrideWith(
            (ref) => MockOrdersRepository(
              ref.watch(mockFixturesProvider),
              ref.watch(mockOrderBookProvider),
              signedInPhone: () => ref.read(sessionProvider).user?.phone,
              progression: MockOrderProgression(
                callsPerStep: 1,
                outcome: outcome,
                includeFixtures: true,
              ),
            ),
          ),
        );

    // The mock reads its fixtures from the asset bundle, which needs real
    // time to answer.
    Future<void> settleReads(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    Future<void> pollUntil(TestApp app, String location) async {
      await settleReads(app.tester);
      for (var i = 0; i < 6 && _top(app) != location; i++) {
        await app.tester.pump(OrderPollingController.interval);
        await settleReads(app.tester);
      }
    }

    setUp(() => MockDelay.duration = Duration.zero);
    tearDown(() => MockDelay.duration = MockDelay.standard);

    _test('a confirmed order reaches 06a', (tester) async {
      final app = await openMock(tester, MockOrderOutcome.ready);
      await pollUntil(app, '/checkout/success/1201');
      expect(_top(app), '/checkout/success/1201');
    });

    _test('a rejected order reaches the failure route', (tester) async {
      final app = await openMock(tester, MockOrderOutcome.rejected);
      await pollUntil(app, '/checkout/failed/1201');
      expect(_top(app), '/checkout/failed/1201');
    });
  });
}
