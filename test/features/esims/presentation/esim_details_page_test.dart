// Order details, pending (11.1.1a): the payment card's discount lines, the
// status card for each not-yet-ready status, "Complete payment" opening the
// CliQ details, the WhatsApp row, refresh and the errors, plus golden
// images compared with Stitch `0039c240`.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/copy_row.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/cliq_missing_notice.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/order_payment_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';
import '../../../helpers/url_launcher_mock.dart';
import '../../../helpers/widget_test_app.dart';

const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

typedef Json = Map<String, dynamic>;

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Json),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// The raw order of [fixture], as the mock answers it in [languageCode].
  Future<Json> raw(
    WidgetTester tester,
    String fixture, {
    String languageCode = 'ar',
  }) async {
    rootBundle.clear();
    final fixtures = MockFixtures(languageCode: () => languageCode);
    return (await tester.runAsync(() async {
      final body = await fixtures.load('$fixture.json');
      final order = (body['data'] as Json)['order'] as Json;
      return await fixtures.localize(jsonDecode(jsonEncode(order)) as Json);
    }))!;
  }

  Future<Order> order(
    WidgetTester tester,
    String fixture, {
    String languageCode = 'ar',
  }) async =>
      Order.fromJson(await raw(tester, fixture, languageCode: languageCode));

  /// Text with the bidi isolates taken out.
  bool shows(WidgetTester tester, String text) => tester
      .widgetList<Text>(find.byType(Text))
      .any(
        (w) =>
            stripBidiMarks(w.data ?? w.textSpan?.toPlainText() ?? '') == text,
      );

  group('OrderPaymentCard', () {
    Future<void> pumpCard(WidgetTester tester, Order order) async {
      await pumpWidgetInApp(
        tester,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: OrderPaymentCard(order: order),
        ),
      );
    }

    testWidgets('discount: null shows the package price and the total only', (
      tester,
    ) async {
      final o = await order(tester, 'esim_ready');
      expect(o.discount, isNull);
      await pumpCard(tester, o);
      expect(find.text('طريقة الدفع'), findsOneWidget);
      expect(find.text('CliQ'), findsOneWidget);
      // `payment_ref` is not for display (API.md §2.4).
      expect(find.byType(CopyRow), findsNothing);
      expect(find.text('330918'), findsNothing);
      expect(find.text('سعر الباقة'), findsOneWidget);
      expect(find.text('الإجمالي'), findsOneWidget);
      expect(shows(tester, '9.00 د.أ'), isTrue);
      for (final line in ['خصم الباقة', 'خصم الكود', 'خصم الدفع بـ CliQ']) {
        expect(find.text(line), findsNothing, reason: line);
      }
    });

    testWidgets('a package discount only', (tester) async {
      final json = await raw(tester, 'esim_ready');
      json['price'] = {'amount': 7.5, 'currency': 'JOD'};
      json['discount'] = {
        'coupon_code': null,
        'original': {'amount': 9.0, 'currency': 'JOD'},
        'package_discount': {'amount': 1.5, 'currency': 'JOD'},
        'coupon_discount': {'amount': 0.0, 'currency': 'JOD'},
        'payment_discount': {'amount': 0.0, 'currency': 'JOD'},
      };
      await pumpCard(tester, Order.fromJson(json));
      expect(find.text('خصم الباقة'), findsOneWidget);
      expect(find.text('خصم الكود'), findsNothing);
      expect(find.text('خصم الدفع بـ CliQ'), findsNothing);
      expect(shows(tester, '9.00 د.أ'), isTrue, reason: 'package price');
      expect(shows(tester, '-1.50 د.أ'), isTrue);
      expect(shows(tester, '7.50 د.أ'), isTrue, reason: 'total');
      expect(find.byKey(const ValueKey('couponChip')), findsNothing);
    });

    testWidgets('a coupon shows its code chip and the payment discount', (
      tester,
    ) async {
      // JAW20: 15.00 − 3.00 coupon − 0.60 CliQ = 11.40.
      await pumpCard(tester, await order(tester, 'esim_active_data'));
      expect(find.text('خصم الكود'), findsOneWidget);
      expect(find.text('JAW20'), findsOneWidget);
      expect(find.byKey(const ValueKey('couponChip')), findsOneWidget);
      expect(find.text('خصم الدفع بـ CliQ'), findsOneWidget);
      expect(find.text('خصم الباقة'), findsNothing, reason: 'it is 0');
      expect(shows(tester, '15.00 د.أ'), isTrue);
      expect(shows(tester, '-3.00 د.أ'), isTrue);
      expect(shows(tester, '-0.60 د.أ'), isTrue);
      expect(shows(tester, '11.40 د.أ'), isTrue);
    });

    testWidgets('an agent order has no reference row', (tester) async {
      await pumpCard(tester, await order(tester, 'esim_agent'));
      expect(find.text('عن طريق وكيل'), findsOneWidget);
      expect(find.byType(CopyRow), findsNothing);
    });

    testWidgets('a legacy order without a price shows dashes', (tester) async {
      final json = await raw(tester, 'esim_ready');
      json['price'] = null;
      json['cliq'] = null;
      await pumpCard(tester, Order.fromJson(json));
      expect(find.text('—'), findsNWidgets(2));
    });
  });

  group('page', () {
    Future<TestApp> open(
      WidgetTester tester,
      List<Order> orders,
      int id, {
      bool turkeyFlags = false,
    }) async {
      // A phone-sized view, so the content isn't hidden by the tab bar.
      useGoldenPhone(tester);
      final app = await pumpTestApp(
        tester,
        store: MemorySessionStore()
          ..write(StoredSession(token: '7|abc', user: user)),
        config: const RemoteAppConfig(
          support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
        ),
        overrides: [
          ordersRepositoryProvider.overrideWithValue(
            FakeOrdersRepository(orders),
          ),
        ],
      );
      if (turkeyFlags) {
        flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
        addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
      }
      await app.go('/esims');
      app.router.push('/esims/$id');
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('awaiting payment: status, package, payment and no cancel', (
      tester,
    ) async {
      final o = await order(tester, 'esim_awaiting_payment');
      await open(tester, [o], o.id);
      expect(find.text('تفاصيل الطلب'), findsOneWidget);
      expect(find.text('#JW-20261214-0050'), findsOneWidget);
      expect(find.text('بانتظار الدفع'), findsOneWidget);
      expect(find.text('تركيا'), findsOneWidget);
      expect(find.text('إنترنت فقط، بدون رقم أو مكالمات'), findsOneWidget);
      expect(find.text('482913'), findsNothing);
      expect(find.text('كمّل الدفع'), findsOneWidget);
      expect(find.textContaining('إلغاء'), findsNothing);
      expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
    });

    testWidgets('"Complete payment" opens and closes the CliQ details', (
      tester,
    ) async {
      final o = await order(tester, 'esim_awaiting_payment');
      await open(tester, [o], o.id);
      expect(find.byKey(const ValueKey('orderCliqDetails')), findsNothing);

      await tester.ensureVisible(find.text('كمّل الدفع'));
      await tester.tap(find.text('كمّل الدفع'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('orderCliqDetails')), findsOneWidget);
      expect(find.text('تفاصيل التحويل'), findsOneWidget);
      // Alias and amount, from the order's cliq block.
      expect(find.text('JAWROAM'), findsOneWidget);
      expect(find.byType(CopyRow), findsNWidgets(2));
      expect(find.text('482913'), findsNothing);

      await tester.tap(find.text('إخفاء تفاصيل الدفع'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('orderCliqDetails')), findsNothing);
    });

    testWidgets('?pay=1 opens with the transfer details showing', (
      tester,
    ) async {
      final o = await order(tester, 'esim_awaiting_payment');
      final app = await open(tester, [o], o.id);
      app.router.go('/esims/${o.id}?pay=1');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('orderCliqDetails')), findsOneWidget);
      expect(find.text('JAWROAM'), findsOneWidget);
      expect(find.text('إخفاء تفاصيل الدفع'), findsOneWidget);
    });

    testWidgets('a CliQ order without its cliq block says so, with WhatsApp', (
      tester,
    ) async {
      final launched = mockUrlLauncher(tester);
      final json = await raw(tester, 'esim_awaiting_payment');
      // The server has no CliQ number set: no alias to transfer to.
      (json['cliq'] as Json)['alias'] = null;
      final o = Order.fromJson(json);
      expect(o.cliq, isNull);
      await open(tester, [o], o.id);
      expect(find.text('بانتظار الدفع'), findsOneWidget);
      expect(find.text('كمّل الدفع'), findsNothing);
      expect(find.byType(CliqMissingNotice), findsOneWidget);
      expect(find.text('ما قدرنا نعرض تفاصيل التحويل'), findsOneWidget);
      expect(
        find.text(
          'طلبك محفوظ، بس تفاصيل الدفع بـ CliQ ما وصلتنا. لا تحوّل هلأ، '
          'راسلنا على واتساب ومنبعتلك ياها.',
        ),
        findsOneWidget,
      );
      // One WhatsApp row, with the order number and the problem.
      expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
      await tester.ensureVisible(find.text('تواصل معنا'));
      await tester.tap(find.text('تواصل معنا'));
      await tester.pump();
      expect(
        stripBidiMarks(Uri.parse(launched.single).queryParameters['text']!),
        'مرحبا، طلبي رقم JW-20261214-0050 مش ظاهرة فيه تفاصيل التحويل بـ CliQ.',
      );
    });

    testWidgets('an agent or paid order without cliq shows no such error', (
      tester,
    ) async {
      final o = await order(tester, 'esim_processing');
      await open(tester, [o], o.id);
      expect(find.byType(CliqMissingNotice), findsNothing);
    });

    testWidgets('processing shows "being prepared" and no payment button', (
      tester,
    ) async {
      final o = await order(tester, 'esim_processing');
      await open(tester, [o], o.id);
      expect(find.text('قيد التجهيز'), findsOneWidget);
      expect(
        find.text(
          'وصلنا الدفع وعم نجهّز شريحتك، ورح نبعتلك ياها على واتساب أول ما تجهز',
        ),
        findsOneWidget,
      );
      expect(find.text('كمّل الدفع'), findsNothing);
    });

    testWidgets('cancelled and failed show a read-only summary with reason', (
      tester,
    ) async {
      final cancelled = await order(tester, 'esim_cancelled');
      final failed = await order(tester, 'esim_failed');
      final app = await open(tester, [cancelled, failed], cancelled.id);
      expect(find.text('ملغاة'), findsOneWidget);
      expect(
        find.textContaining('ما وصلنا التحويل', findRichText: true),
        findsWidgets,
      );
      expect(find.text('كمّل الدفع'), findsNothing);

      app.router.pop();
      await tester.pumpAndSettle();
      app.router.push('/esims/${failed.id}');
      await tester.pumpAndSettle();
      expect(find.text('فشلت'), findsOneWidget);
      expect(
        find.text(
          'صار خطأ وإحنا نجهّز شريحتك. إذا دفعت، احكي معنا على واتساب ورح نحلها.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a failed pull to refresh keeps the order and says so', (
      tester,
    ) async {
      final orders = [await order(tester, 'esim_awaiting_payment')];
      await open(tester, orders, orders.single.id);
      // The order is gone from the repository: reading it again fails.
      final number = '#${orders.single.orderNumber}';
      orders.clear();
      await tester.fling(
        find.byType(OrderPaymentCard),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(OrderPaymentCard), findsOneWidget);
      expect(shows(tester, number), isTrue);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('an unknown order shows the error view', (tester) async {
      await open(tester, const [], 999);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byType(EsimDetailsPage), findsOneWidget);
    });

    testWidgets('English is left to right', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      final o = await order(
        tester,
        'esim_awaiting_payment',
        languageCode: 'en',
      );
      await open(tester, [o], o.id);
      expect(find.text('Order details'), findsOneWidget);
      expect(find.text('Awaiting payment'), findsOneWidget);
      expect(find.text('Complete payment'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(EsimDetailsPage))),
        TextDirection.ltr,
      );
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('11.1.1a, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        final o = await order(
          tester,
          'esim_awaiting_payment',
          languageCode: locale.languageCode,
        );
        useGoldenPhone(tester);
        final app = await pumpTestApp(
          tester,
          store: MemorySessionStore()
            ..write(StoredSession(token: '7|abc', user: user)),
          config: const RemoteAppConfig(
            support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
          ),
          overrides: [
            ordersRepositoryProvider.overrideWithValue(
              FakeOrdersRepository([o]),
            ),
          ],
        );
        flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
        addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
        await app.go('/esims');
        app.router.push('/esims/${o.id}');
        await tester.pumpAndSettle();
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(EsimDetailsPage),
          matchesGoldenFile(goldenFile('11.1.1a_order_pending', locale)),
        );
      });
    }
  });
}
