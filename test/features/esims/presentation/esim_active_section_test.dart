// Order details, active (11.1.1c, T-4.6): the "نشطة" badge, the usage for
// a data, an unlimited (whole plan + daily cap text, API.md §2.4) and a
// not-yet-read eSIM, the days left, the installed install card, the payment
// card with the coupon, no invoice, "اشحن الشريحة" on WhatsApp when
// `can_top_up` is true and "اشتري باقة جديدة" otherwise, the expired variant
// without install actions, pull to refresh, and golden images compared with
// Stitch `a1d83566`.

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
import 'package:jawroam_app/features/packages/presentation/destination_packages_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';
import '../../../helpers/url_launcher_mock.dart';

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

/// The destination page (02 / 03) on screen, by its slug.
List<String> shownDestinations() => find
    .byType(DestinationPackagesPage)
    .evaluate()
    .map((e) => (e.widget as DestinationPackagesPage).slug)
    .toList();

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
    Json esimChanges = const {},
  }) async {
    rootBundle.clear();
    final fixtures = MockFixtures(languageCode: () => languageCode);
    final json = (await tester.runAsync(() async {
      final body = await fixtures.load('$name.json');
      final raw = (body['data'] as Json)['order'] as Json;
      return fixtures.localize(jsonDecode(jsonEncode(raw)) as Json);
    }))!;
    final esim = json['esim'] as Json?;
    return Order.fromJson({
      ...json,
      if (esim != null) 'esim': {...esim, ...esimChanges},
      ...changes,
    });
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
    RemoteAppConfig config = _config,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: config,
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
    // can_top_up: top up on WhatsApp, no "buy a new plan". No invoice
    // (Post-MVP).
    expect(find.byKey(const ValueKey('orderTopUp')), findsOneWidget);
    expect(find.text('اشحن الشريحة'), findsOneWidget);
    expect(find.byKey(const ValueKey('orderBuyNewPlan')), findsNothing);
    expect(find.textContaining('الفاتورة'), findsNothing);
  });

  clocked('top up opens WhatsApp with the destination, plan and order', (
    tester,
  ) async {
    final launched = mockUrlLauncher(tester);
    final o = await order(tester, 'esim_active_data');
    await open(tester, _SequenceOrders([o]));
    final button = find.byKey(const ValueKey('orderTopUp'));
    await tester.ensureVisible(button);
    await tester.pump();
    expect(tester.getSize(button).height, 48);
    await tester.tap(button);
    await tester.pump();
    expect(launched, hasLength(1));
    final uri = Uri.parse(launched.single);
    expect(uri.host, 'wa.me');
    expect(uri.path, '/962790000000');
    expect(
      stripBidiMarks(uri.queryParameters['text']!),
      'مرحبا، بدي أشحن شريحة تركيا، باقة 5 GB • 30 يوم، '
      'رقم الطلب JW-20261210-0033.',
    );
    // The plan's parts are isolated, so WhatsApp shows them in order too.
    expect(
      uri.queryParameters['text'],
      contains('${kLri}5 GB$kPdi • ${kFsi}30 يوم$kPdi'),
    );
  });

  clocked('no top up: "buy a new plan" opens the destination', (tester) async {
    final o = await order(tester, 'esim_active_unlimited');
    expect(o.esim!.canTopUp, isFalse);
    await open(tester, _SequenceOrders([o]));
    expect(find.byKey(const ValueKey('orderTopUp')), findsNothing);
    final button = find.byKey(const ValueKey('orderBuyNewPlan'));
    expect(find.text('اشتري باقة جديدة'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(shownDestinations(), ['turkey']);
  });

  clocked('top up needs the WhatsApp number, else "buy a new plan"', (
    tester,
  ) async {
    final o = await order(tester, 'esim_active_data');
    await open(tester, _SequenceOrders([o]), config: const RemoteAppConfig());
    expect(find.byKey(const ValueKey('orderTopUp')), findsNothing);
    expect(find.byKey(const ValueKey('orderBuyNewPlan')), findsOneWidget);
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
    // An expired eSIM is never topped up, even if the flag says so.
    expect(find.byKey(const ValueKey('orderTopUp')), findsNothing);
    expect(find.byKey(const ValueKey('orderBuyNewPlan')), findsOneWidget);
  });

  clocked('expired with can_top_up still offers a new plan (region)', (
    tester,
  ) async {
    final o = await order(
      tester,
      'esim_expired',
      esimChanges: {'can_top_up': true},
    );
    expect(o.esim!.canTopUp, isTrue);
    await open(tester, _SequenceOrders([o]));
    expect(find.byKey(const ValueKey('orderTopUp')), findsNothing);
    final button = find.byKey(const ValueKey('orderBuyNewPlan'));
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(shownDestinations(), ['europe']);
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

  clocked('active without install data: "being prepared", then contact us '
      'on WhatsApp', (tester) async {
    final launched = mockUrlLauncher(tester);
    final o = await order(
      tester,
      'esim_active_data',
      esimChanges: {
        'install': {'available': false, 'lpa': null},
      },
    );
    await open(tester, _SequenceOrders([o]));
    expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
    expect(find.byType(QrView), findsNothing);

    await tester.pump(ActiveSection.installTimeout);
    expect(find.text('عم نجهّز شريحتك'), findsNothing);
    expect(find.text('بيانات التثبيت تأخّرت'), findsOneWidget);
    final contact = find.byKey(const ValueKey('installLateContact'));
    await tester.ensureVisible(contact);
    await tester.pump();
    await tester.tap(contact);
    await tester.pump();
    final uri = Uri.parse(launched.single);
    expect(uri.host, 'wa.me');
    expect(
      stripBidiMarks(uri.queryParameters['text']!),
      'مرحبا، طلبي رقم ${o.orderNumber} شغّال بس بيانات التثبيت (رمز QR) '
      'مش ظاهرة.',
    );
    expect(uri.query, isNot(contains('+')));
  });

  clocked('English top-up message and labels', (tester) async {
    final launched = mockUrlLauncher(tester);
    final o = await order(tester, 'esim_active_data', languageCode: 'en');
    await open(tester, _SequenceOrders([o]), locale: 'en');
    expect(find.text('Top up this eSIM'), findsOneWidget);
    final button = find.byKey(const ValueKey('orderTopUp'));
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(
      stripBidiMarks(Uri.parse(launched.single).queryParameters['text']!),
      'Hi, I’d like to top up my Turkey eSIM, 5 GB • 30 days plan, '
      'order JW-20261210-0033.',
    );
  });

  clocked('English: "Buy a new plan" without top-up', (tester) async {
    final o = await order(tester, 'esim_active_unlimited', languageCode: 'en');
    await open(tester, _SequenceOrders([o]), locale: 'en');
    expect(find.text('Buy a new plan'), findsOneWidget);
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

      // No Stitch frame: the install card's late state, from its own parts.
      clocked('11.1.1c_order_active_install_late, ${locale.languageCode}', (
        tester,
      ) async {
        final o = await order(
          tester,
          'esim_active_data',
          languageCode: locale.languageCode,
          esimChanges: {
            'install': {'available': false, 'lpa': null},
          },
        );
        await open(tester, _SequenceOrders([o]), locale: locale.languageCode);
        await tester.pump(ActiveSection.installTimeout);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(EsimDetailsPage),
          matchesGoldenFile(
            goldenFile('11.1.1c_order_active_install_late', locale),
          ),
        );
      });
    }
  });
}
