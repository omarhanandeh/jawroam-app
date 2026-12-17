// Order details, ready to install (11.1.1b, T-4.5): the install card with
// the WhatsApp line, quick install, the QR and the install-steps row; the
// payment card; no invoice; "being prepared" with polling every 15 s while
// visible, until the install data arrives (fake and mock); polling stops on
// leaving; and golden images compared with Stitch `f3ca2f3f`.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/qr_view.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/esims/presentation/install_polling.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/ready_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

typedef Json = Map<String, dynamic>;

const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// Answers `GET /esims/{id}` from [answers] in turn (the last one again
/// after that); an empty list.
class _SequenceOrders implements OrdersRepository {
  _SequenceOrders(this.answers);

  final List<Order> answers;
  int calls = 0;

  @override
  Future<Order> get(int id) async {
    calls++;
    return answers[(calls - 1).clamp(0, answers.length - 1)];
  }

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) async => const OrderPage(
    items: [],
    pagination: Pagination(page: 1, perPage: 20, total: 0, hasMore: false),
  );
}

TestApp? _opened;

/// [testWidgets] that leaves the page at the end, so a poll timer is
/// cancelled before the test checks for pending timers.
void _test(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (tester) async {
    _opened = null;
    await body(tester);
    final app = _opened;
    if (app != null) {
      // The شرائحي branch keeps its stack on another tab: going to its root
      // removes the page.
      app.router.go('/esims');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}

void main() {
  late User user;
  late Map<String, Json> json;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    MockDelay.duration = Duration.zero;
    final fixtures = MockFixtures();
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Json),
    );
    json = {
      for (final name in [
        'esim_ready',
        'esim_ready_preparing',
        'esim_active_data',
      ])
        name: await fixtures.data('$name.json', (d) => d['order'] as Json),
    };
  });

  /// The fixture [name] as order 1203, with [changes].
  Order order(String name, [Json changes = const {}]) =>
      Order.fromJson({...json[name]!, 'id': 1203, ...changes});

  Future<TestApp> open(
    WidgetTester tester, {
    int id = 1203,
    OrdersRepository? orders,
    Override? ordersOverride,
    String locale = 'ar',
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: _config,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [
        ordersOverride ?? ordersRepositoryProvider.overrideWithValue(orders!),
      ],
    );
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
    // Not pumpAndSettle: the mock's list has pulsing "active" badges.
    app.router.go('/esims');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    unawaited(app.router.push('/esims/$id'));
    // Not pumpAndSettle: "being prepared" has a spinner.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    _opened = app;
    return app;
  }

  _test('ready: install card, payment card, no invoice and no polling', (
    tester,
  ) async {
    final orders = _SequenceOrders([order('esim_ready')]);
    await open(tester, orders: orders);
    expect(find.byType(ReadySection), findsOneWidget);
    expect(find.text('تفاصيل الطلب'), findsOneWidget);
    expect(find.text('تركيا'), findsOneWidget);
    expect(find.text('التثبيت'), findsOneWidget);
    expect(
      find.textContaining('انبعتت الشريحة على واتساب', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('تثبيت سريع'), findsOneWidget);
    expect(find.text('أو امسح الرمز'), findsOneWidget);
    expect(find.byType(QrView), findsOneWidget);
    expect(find.text('حفظ الصورة'), findsOneWidget);
    expect(find.text('خطوات التثبيت'), findsOneWidget);
    expect(find.text('طريقة الدفع'), findsOneWidget);
    expect(find.text('الإجمالي'), findsOneWidget);
    expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
    expect(find.textContaining('الفاتورة'), findsNothing);
    // No status card in 11.1.1b.
    expect(find.text('جاهزة'), findsNothing);

    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 1);
  });

  _test('the install-steps row opens the install guide', (tester) async {
    final app = await open(
      tester,
      orders: _SequenceOrders([order('esim_ready')]),
    );
    // Clear of the tab bar.
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خطوات التثبيت'));
    await tester.pumpAndSettle();
    expect(find.byType(InstallStepsPage), findsOneWidget);
    expect(find.text('تثبيت الشريحة على Android'), findsOneWidget);
    app.router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(ReadySection), findsOneWidget);
  });

  _test('being prepared: reads every 15 s, then shows the install card', (
    tester,
  ) async {
    final orders = _SequenceOrders([
      order('esim_ready_preparing'),
      order('esim_ready_preparing'),
      order('esim_ready'),
    ]);
    await open(tester, orders: orders);
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    expect(find.text('تثبيت سريع'), findsNothing);
    expect(find.byType(QrView), findsNothing);
    // The payment card shows meanwhile.
    expect(find.text('طريقة الدفع'), findsOneWidget);
    expect(orders.calls, 1);

    await tester.pump(const Duration(seconds: 13));
    expect(orders.calls, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(orders.calls, 2);
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);

    await tester.pump(OrderPoller.interval);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(orders.calls, 3);
    expect(find.text('عم نجهّز شريحتك'), findsNothing);
    expect(find.text('تثبيت سريع'), findsOneWidget);
    expect(find.byType(QrView), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 3, reason: 'polling ends with the install data');
  });

  _test('polling stops when the user leaves the page', (tester) async {
    final orders = _SequenceOrders([order('esim_ready_preparing')]);
    final app = await open(tester, orders: orders);
    expect(orders.calls, 1);
    app.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EsimDetailsPage), findsNothing);
    await tester.pump(const Duration(seconds: 90));
    expect(orders.calls, 1);
  });

  _test('no polling while another page covers it', (tester) async {
    final orders = _SequenceOrders([order('esim_ready_preparing')]);
    final app = await open(tester, orders: orders);
    unawaited(app.router.push('/install-steps'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 1);
    app.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(orders.calls, 2, reason: 'the poll that fell due runs on return');
  });

  _test('pull to refresh with the install data ends the polling', (
    tester,
  ) async {
    final orders = _SequenceOrders([
      order('esim_ready_preparing'),
      order('esim_ready'),
    ]);
    await open(tester, orders: orders);
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    await tester.fling(find.byType(ListView).last, const Offset(0, 400), 1000);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(orders.calls, 2);
    expect(find.text('تثبيت سريع'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 2);
  });

  _test('an order activated meanwhile is read again and changes layout', (
    tester,
  ) async {
    final orders = _SequenceOrders([
      order('esim_ready_preparing'),
      order('esim_active_data', {'id': 1203}),
    ]);
    await open(tester, orders: orders);
    await tester.pump(OrderPoller.interval);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    // The poll, then the page's own read.
    expect(orders.calls, 3);
    expect(find.byType(ReadySection), findsNothing);
    expect(find.byType(EsimDetailsPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(orders.calls, 3);
  });

  _test('the mock: esim_ready_preparing, then the install card', (
    tester,
  ) async {
    await open(
      tester,
      id: 1204,
      ordersOverride: ordersRepositoryProvider.overrideWith(
        (ref) => MockOrdersRepository(
          ref.watch(mockFixturesProvider),
          ref.watch(mockOrderBookProvider),
          signedInPhone: () => ref.read(sessionProvider).user?.phone,
        ),
      ),
    );
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    // Read 2 (the first poll) is still preparing; read 3 has the data.
    await tester.pump(OrderPoller.interval);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    await tester.pump(OrderPoller.interval);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('عم نجهّز شريحتك'), findsNothing);
    expect(find.text('تثبيت سريع'), findsOneWidget);
    expect(find.byType(QrView), findsOneWidget);
  });

  _test('English is left to right', (tester) async {
    await open(
      tester,
      orders: _SequenceOrders([order('esim_ready')]),
      locale: 'en',
    );
    expect(find.text('Order details'), findsOneWidget);
    expect(find.text('Install steps'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ReadySection))),
      TextDirection.ltr,
    );
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      for (final (fixture, name) in [
        ('esim_ready', '11.1.1b_order_ready'),
        ('esim_ready_preparing', '11.1.1b_order_preparing'),
      ]) {
        _test('$name, ${locale.languageCode}', (tester) async {
          rootBundle.clear();
          final fixtures = MockFixtures(
            languageCode: () => locale.languageCode,
          );
          final raw = (await tester.runAsync(
            () => fixtures.localize(
              jsonDecode(jsonEncode(json[fixture])) as Json,
            ),
          ))!;
          await open(
            tester,
            id: raw['id'] as int,
            orders: _SequenceOrders([Order.fromJson(raw)]),
            locale: locale.languageCode,
          );
          await pumpUntilPainted(tester);
          await expectLater(
            find.byType(EsimDetailsPage),
            matchesGoldenFile(goldenFile(name, locale)),
          );
        });
      }
    }
  });
}
