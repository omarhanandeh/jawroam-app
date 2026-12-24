import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/utils/formatters.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/order_card.dart';
import 'package:jawroam_app/core/widgets/price_text.dart';
import 'package:jawroam_app/core/widgets/status_badge.dart';
import 'package:jawroam_app/core/widgets/usage_bar.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';
import '../../helpers/titles.dart';

const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

const _gb = 1024 * 1024 * 1024;

Order _order({
  String status = 'active',
  String paymentMethod = 'cliq',
  Object? price = const {'amount': 6.5, 'currency': 'JOD'},
  String destinationName = 'تركيا',
  String destinationType = 'country',
  String? createdAt = '2026-12-03T09:30:00+00:00',
  num dataGb = 5,
  int days = 15,
}) => Order.fromJson({
  'id': 1201,
  'order_number': 'JW-20261203-0042',
  'status': status,
  'cancel_reason': null,
  'payment_method': paymentMethod,
  'price': price,
  'created_at': createdAt,
  'paid_at': null,
  'package': {
    'package_id': 318,
    'type': 'data',
    'name': 'Turkey 5GB 15 Days',
    'data_gb': dataGb,
    'data_mb': (dataGb * 1024).round(),
    'days': days,
    'daily_cap': null,
    'destination': {
      'code': destinationType == 'country' ? 'TR' : 'EU',
      'slug': 'turkey',
      'name': destinationName,
      'flag_url': destinationType == 'country'
          ? 'https://cdn.example.com/flags/tr.svg'
          : null,
      'type': destinationType,
    },
  },
  'cliq': null,
  'discount': null,
  'esim': null,
});

final _now = DateTime.utc(2026, 12, 13, 9, 10);

EsimUsage _data() => EsimUsage.fromJsonOrNull({
  'used_bytes': (2.1 * _gb).round(),
  'total_bytes': 5 * _gb,
  'remaining_bytes': (2.9 * _gb).round(),
  'unlimited': false,
  'updated_at': '2026-12-13T09:00:00+00:00',
})!;

EsimUsage _unlimited() => EsimUsage.fromJsonOrNull({
  'used_bytes': (12.4 * _gb).round(),
  'total_bytes': null,
  'remaining_bytes': null,
  'unlimited': true,
  'updated_at': '2026-12-13T06:00:00+00:00',
})!;

String _plain(String text) => stripBidiMarks(text);

bool _hasText(WidgetTester tester, String text) => tester
    .widgetList<Text>(find.byType(Text))
    .any((w) => _plain(w.data ?? '') == text);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('OrderCard', () {
    testWidgets('shows the title, price, number, date, method and status', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: OrderCard(order: _order()),
        ),
      );
      expect(find.text(isolatedTitle('تركيا • 5 GB • 15 يوم')), findsOneWidget);
      expect(find.text('#JW-20261203-0042'), findsOneWidget);
      expect(find.text('3 ديسمبر 2026'), findsOneWidget);
      expect(find.text('CliQ'), findsOneWidget);
      expect(find.byIcon(Symbols.account_balance), findsOneWidget);
      expect(find.byType(StatusBadge), findsOneWidget);
      expect(find.text('نشطة'), findsOneWidget);
      expect(find.byType(PriceText), findsOneWidget);
    });

    testWidgets('a card order shows the card icon and label in English', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: OrderCard(
          order: _order(paymentMethod: 'card', destinationName: 'Turkey'),
        ),
      );
      expect(
        find.text(isolatedTitle('Turkey • 5 GB • 15 days')),
        findsOneWidget,
      );
      expect(find.text('3 December 2026'), findsOneWidget);
      expect(find.text('Card'), findsOneWidget);
      expect(find.byIcon(Symbols.credit_card), findsOneWidget);
    });

    testWidgets('a legacy order without a price or date', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: OrderCard(order: _order(price: null, createdAt: null)),
      );
      expect(find.text('—'), findsOneWidget);
      expect(find.text('•'), findsNothing);
    });

    testWidgets('actions show under a divider and are tappable', (
      tester,
    ) async {
      var details = 0;
      var opened = 0;
      await pumpWidgetInApp(
        tester,
        child: OrderCard(
          order: _order(),
          onTap: () => opened++,
          actions: [
            OrderCardAction(
              icon: Symbols.sim_card,
              label: 'تفاصيل الشريحة',
              onPressed: () => details++,
            ),
          ],
        ),
      );
      await tester.tap(find.text('تفاصيل الشريحة'));
      expect(details, 1);
      expect(opened, 0);
      await tester.tap(find.text('CliQ'));
      expect(opened, 1);
      expect(
        tester.getSize(find.byType(OrderCardAction)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('without actions there is no action row', (tester) async {
      await pumpWidgetInApp(tester, child: OrderCard(order: _order()));
      expect(find.byType(OrderCardAction), findsNothing);
    });
  });

  group('UsageBar', () {
    testWidgets('data: used of total, left, last updated and the fill', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: SizedBox(
          width: 300,
          child: UsageBar(usage: _data(), now: _now),
        ),
      );
      expect(_hasText(tester, 'مستخدم 2.1 GB من 5 GB'), isTrue);
      expect(_hasText(tester, 'متبقي 2.9 GB'), isTrue);
      expect(_hasText(tester, 'آخر تحديث: قبل 10 دقائق'), isTrue);
      final fill = tester.widget<FractionallySizedBox>(
        find.byKey(const ValueKey('usageFill')),
      );
      expect(fill.widthFactor, closeTo(0.42, 0.001));
    });

    testWidgets('data in English', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: SizedBox(
          width: 300,
          child: UsageBar(usage: _data(), now: _now),
        ),
      );
      expect(_hasText(tester, '2.1 GB used of 5 GB'), isTrue);
      expect(_hasText(tester, '2.9 GB left'), isTrue);
      expect(_hasText(tester, 'Last updated: 10 minutes ago'), isTrue);
    });

    testWidgets('unlimited: used with no total and no bar', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: SizedBox(
          width: 300,
          child: UsageBar(usage: _unlimited(), now: _now),
        ),
      );
      expect(_hasText(tester, 'مستخدم 12.4 GB بالمجمل'), isTrue);
      // The package chip says it; the bar doesn't repeat it.
      expect(find.text('غير محدودة'), findsNothing);
      expect(find.textContaining('من'), findsNothing);
      expect(find.byKey(const ValueKey('usageTrack')), findsNothing);
      expect(_hasText(tester, 'آخر تحديث: قبل 3 ساعات'), isTrue);
    });

    testWidgets('no reading yet: usage not available', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const SizedBox(width: 300, child: UsageBar(usage: null)),
      );
      expect(find.text('بيانات الاستهلاك مش متوفرة لسا'), findsOneWidget);
      final fill = tester.widget<FractionallySizedBox>(
        find.byKey(const ValueKey('usageFill')),
      );
      expect(fill.widthFactor, 0);
    });

    testWidgets('the fill starts on the start side', (tester) async {
      for (final (locale, rtl) in [
        (const Locale('ar'), true),
        (const Locale('en'), false),
      ]) {
        await pumpWidgetInApp(
          tester,
          locale: locale,
          child: SizedBox(
            width: 300,
            child: UsageBar(key: ValueKey(locale), usage: _data(), now: _now),
          ),
        );
        final track = tester.getRect(find.byKey(const ValueKey('usageTrack')));
        final fill = tester.getRect(find.byKey(const ValueKey('usageFill')));
        if (rtl) {
          expect(fill.right, track.right);
        } else {
          expect(fill.left, track.left);
        }
      }
    });
  });

  group('formatTimeAgo', () {
    final now = DateTime.utc(2026, 12, 13, 12);
    String ar(Duration ago) =>
        formatTimeAgo(now.subtract(ago), const Locale('ar'), now: now);
    String en(Duration ago) =>
        formatTimeAgo(now.subtract(ago), const Locale('en'), now: now);

    test('Arabic forms', () {
      expect(ar(const Duration(seconds: 20)), 'هلأ');
      expect(ar(const Duration(minutes: 1)), 'قبل دقيقة');
      expect(ar(const Duration(minutes: 2)), 'قبل دقيقتين');
      expect(ar(const Duration(minutes: 10)), 'قبل 10 دقائق');
      expect(ar(const Duration(minutes: 45)), 'قبل 45 دقيقة');
      expect(ar(const Duration(hours: 1)), 'قبل ساعة');
      expect(ar(const Duration(hours: 2)), 'قبل ساعتين');
      expect(ar(const Duration(hours: 5)), 'قبل 5 ساعات');
    });

    test('English forms', () {
      expect(en(const Duration(seconds: 20)), 'just now');
      expect(en(const Duration(minutes: 1)), '1 minute ago');
      expect(en(const Duration(minutes: 10)), '10 minutes ago');
      expect(en(const Duration(hours: 1)), '1 hour ago');
      expect(en(const Duration(hours: 5)), '5 hours ago');
    });

    test('a day or more shows the date, the future reads as now', () {
      final old = now.subtract(const Duration(days: 2));
      expect(
        formatTimeAgo(old, const Locale('en'), now: now),
        formatDateTime(old, const Locale('en')),
      );
      expect(en(const Duration(minutes: -5)), 'just now');
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('order cards and usage, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 1000) * goldenPixelRatio;
        flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
        addTearDown(() => flagSvgLoader = SvgNetworkLoader.new);
        final ar = locale.languageCode == 'ar';
        final details = ar ? 'تفاصيل الشريحة' : 'eSIM details';
        final pay = ar ? 'كمّل الدفع' : 'Complete payment';
        final turkey = ar ? 'تركيا' : 'Turkey';
        final europe = ar ? 'أوروبا' : 'Europe';
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  OrderCard(
                    order: _order(destinationName: turkey),
                    actions: [
                      OrderCardAction(
                        icon: Symbols.sim_card,
                        label: details,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OrderCard(
                    order: _order(
                      status: 'awaiting_payment',
                      destinationName: europe,
                      destinationType: 'region',
                      price: const {'amount': 14.5, 'currency': 'JOD'},
                      dataGb: 10,
                      days: 30,
                    ),
                    actions: [OrderCardAction(label: pay, onPressed: () {})],
                  ),
                  const SizedBox(height: 12),
                  OrderCard(
                    order: _order(
                      status: 'cancelled',
                      destinationName: turkey,
                      paymentMethod: 'card',
                    ),
                  ),
                  const SizedBox(height: 24),
                  UsageBar(usage: _data(), now: _now),
                  const SizedBox(height: 24),
                  UsageBar(usage: _unlimited(), now: _now),
                  const SizedBox(height: 24),
                  const UsageBar(usage: null),
                ],
              ),
            ),
            locale: locale,
          ),
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/order_usage_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
