// Order details, active (11.1.1c, T-4.6): the "نشطة" badge, the usage for
// a data, an unlimited (whole plan + daily cap text, API.md §2.4) and a
// not-yet-read eSIM, the days left, the installed install card, the payment
// card with the coupon, no top up or invoice, the expired variant without
// install actions, pull to refresh, and golden images compared with Stitch
// `a1d83566`.

import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/install_card.dart';
import 'package:jawroam_app/core/widgets/qr_view.dart';
import 'package:jawroam_app/core/widgets/status_badge.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/esims/presentation/widgets/active_section.dart';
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

/// Ten minutes after the fixtures' last usage reading.
final _now = DateTime.utc(2026, 12, 13, 9, 10);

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

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    MockDelay.duration = Duration.zero;
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Json),
    );
  });

  /// The fixture [name], as the mock answers it in [languageCode].
  Future<Order> order(
    WidgetTester tester,
    String name, {
    String languageCode = 'ar',
    Json changes = const {},
  }) async {
    rootBundle.clear();
    final fixtures = MockFixtures(languageCode: () => languageCode);
    final json = (await tester.runAsync(() async {
      final body = await fixtures.load('$name.json');
      final raw = (body['data'] as Json)['order'] as Json;
      return fixtures.localize(jsonDecode(jsonEncode(raw)) as Json);
    }))!;
    return Order.fromJson({...json, ...changes});
  }

  /// Text with the bidi isolates taken out.
  bool shows(WidgetTester tester, String text) => tester
      .widgetList<Text>(find.byType(Text))
      .any(
        (w) =>
            stripBidiMarks(w.data ?? w.textSpan?.toPlainText() ?? '') == text,
      );

  /// Opens `/esims/:id` for [orders]' first order, with the clock at
  /// [_now]. Not pumpAndSettle: the "نشطة" dot pulses for ever.
  Future<TestApp> open(
    WidgetTester tester,
    _SequenceOrders orders, {
    String locale = 'ar',
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: _config,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [ordersRepositoryProvider.overrideWithValue(orders)],
    );
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
    app.router.go('/esims');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    unawaited(app.router.push('/esims/${orders.answers.first.id}'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return app;
  }

  /// Runs [body] with the clock fixed at [_now].
  void clocked(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        name,
        (tester) => withClock(Clock.fixed(_now), () async {
          await body(tester);
        }),
      );

  clocked('active data: badge, usage, days left and the installed card', (
    tester,
  ) async {
    final o = await order(tester, 'esim_active_data');
    await open(tester, _SequenceOrders([o]));
    expect(find.byType(ActiveSection), findsOneWidget);
    expect(find.byType(StatusBadge), findsOneWidget);
    expect(find.text('نشطة'), findsOneWidget);
    expect(find.text('تركيا'), findsOneWidget);
    // The usage replaces the "data only" line.
    expect(find.text('إنترنت فقط، بدون رقم أو مكالمات'), findsNothing);
    expect(find.byKey(const ValueKey('usageFill')), findsOneWidget);
    expect(shows(tester, 'مستخدم 1.2 GB من 5 GB'), isTrue);
    expect(shows(tester, 'متبقي 3.8 GB'), isTrue);
    expect(shows(tester, 'متبقي 29 يوم على انتهاء الباقة'), isTrue);
    expect(shows(tester, 'آخر تحديث: قبل 10 دقائق'), isTrue);
    expect(find.byKey(const ValueKey('usageCap')), findsNothing);

    final card = tester.widget<InstallCard>(find.byType(InstallCard));
    expect(card.look, InstallCardLook.installed);
    expect(find.byType(QrView), findsOneWidget);

    // The payment card with the coupon chip (JAW20).
    expect(find.text('JAW20'), findsOneWidget);
    expect(find.text('خصم الكود'), findsOneWidget);
    expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
    // No top up and no invoice (Post-MVP).
    expect(find.text('شحن الباقة'), findsNothing);
    expect(find.textContaining('الفاتورة'), findsNothing);
  });

  clocked('active unlimited: used in total, no bar, the daily cap as text', (
    tester,
  ) async {
    final o = await order(tester, 'esim_active_unlimited');
    expect(o.esim!.usage!.daily, isNull);
    await open(tester, _SequenceOrders([o]));
    expect(find.byKey(const ValueKey('usageFill')), findsNothing);
    expect(shows(tester, 'مستخدم 3 GB بالمجمل'), isTrue);
    // Once, on the package chip.
    expect(find.text('غير محدودة'), findsOneWidget);
    // The same wording as the package card.
    final cap = tester.widget<Text>(find.byKey(const ValueKey('usageCap')));
    expect(
      stripBidiMarks(cap.data!).replaceAll(' ', ' '),
      '1 GB بسرعة عالية يومياً، بعدها 512 Kbps',
    );
    expect(shows(tester, 'متبقي 5 أيام على انتهاء الباقة'), isTrue);
  });

  clocked('active without a reading yet: usage not available', (tester) async {
    final o = await order(tester, 'esim_active_no_usage');
    await open(tester, _SequenceOrders([o]));
    expect(find.text('بيانات الاستهلاك مش متوفرة لسا'), findsOneWidget);
    expect(find.byType(InstallCard), findsOneWidget);
    expect(find.byKey(const ValueKey('orderValidity')), findsOneWidget);
  });

  clocked('expired: greyed out, the end date, no install actions', (
    tester,
  ) async {
    final o = await order(tester, 'esim_expired');
    await open(tester, _SequenceOrders([o]));
    expect(find.byType(ActiveSection), findsOneWidget);
    expect(find.text('منتهية'), findsOneWidget);
    expect(find.byType(ColorFiltered), findsWidgets);
    expect(
      find.textContaining('انتهت الباقة بتاريخ', findRichText: true),
      findsOneWidget,
    );
    expect(find.byType(InstallCard), findsNothing);
    expect(find.text('تثبيت سريع'), findsNothing);
    expect(find.text('حفظ الصورة'), findsNothing);
    expect(find.text('طريقة الدفع'), findsOneWidget);
  });

  clocked('pull to refresh reloads the usage', (tester) async {
    final first = await order(tester, 'esim_active_data');
    final raw = await tester.runAsync(() async {
      final body = await MockFixtures().load('esim_active_data.json');
      return (body['data'] as Json)['order'] as Json;
    });
    final esim = jsonDecode(jsonEncode(raw!['esim'])) as Json;
    (esim['usage'] as Json)
      ..['used_bytes'] = 2684354560
      ..['remaining_bytes'] = 2684354560;
    final refreshed = Order.fromJson({...raw, 'esim': esim});

    final orders = _SequenceOrders([first, refreshed]);
    await open(tester, orders);
    expect(shows(tester, 'مستخدم 1.2 GB من 5 GB'), isTrue);
    await tester.fling(find.byType(ListView).last, const Offset(0, 400), 1000);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(orders.calls, 2);
    expect(shows(tester, 'مستخدم 2.5 GB من 5 GB'), isTrue);
    expect(shows(tester, 'متبقي 2.5 GB'), isTrue);
  });

  clocked('English is left to right', (tester) async {
    final o = await order(tester, 'esim_active_unlimited', languageCode: 'en');
    await open(tester, _SequenceOrders([o]), locale: 'en');
    expect(find.text('Active'), findsOneWidget);
    expect(shows(tester, '3 GB used in total'), isTrue);
    final cap = tester.widget<Text>(find.byKey(const ValueKey('usageCap')));
    expect(
      stripBidiMarks(cap.data!).replaceAll(' ', ' '),
      '1 GB high speed per day, then 512 Kbps',
    );
    expect(
      Directionality.of(tester.element(find.byType(ActiveSection))),
      TextDirection.ltr,
    );
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      for (final (fixture, name) in [
        ('esim_active_data', '11.1.1c_order_active'),
        ('esim_active_unlimited', '11.1.1c_order_active_unlimited'),
        ('esim_expired', '11.1.1c_order_expired'),
      ]) {
        clocked('$name, ${locale.languageCode}', (tester) async {
          final o = await order(
            tester,
            fixture,
            languageCode: locale.languageCode,
          );
          await open(tester, _SequenceOrders([o]), locale: locale.languageCode);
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
