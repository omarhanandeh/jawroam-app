import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/best_value_badge.dart';
import 'package:jawroam_app/core/widgets/duration_chips.dart';
import 'package:jawroam_app/core/widgets/package_card.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/domain/package_offers.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

Package _package({
  PackageType type = PackageType.data,
  int days = 7,
  num? gb,
  int? mb,
  DailyCap? cap,
  num price = 4.5,
  num? original,
  bool bestValue = false,
}) => Package(
  offerId: '$type:$days:$gb:$mb:$price',
  packageId: 1,
  type: type,
  name: 'API name',
  days: days,
  dataGb: gb,
  dataMb: mb,
  dailyCap: cap,
  price: Money(price, 'JOD'),
  originalPrice: original == null ? null : Money(original, 'JOD'),
  bestValue: bestValue,
  popular: false,
  speed: '4G/5G',
  operators: const [],
  topupSupported: false,
  validityStarts: null,
  coveredCountriesCount: 1,
);

final _fiveGb = _package(gb: 5, mb: 5120, days: 15, price: 6.5);
final _halfGb = _package(gb: 0.49, mb: 500, price: 2.5);
final _unlimitedDaily = _package(
  type: PackageType.unlimited,
  price: 21,
  cap: const DailyCap(
    dataGb: 1,
    dataMb: 1024,
    afterCap: '512 Kbps',
    perDay: true,
  ),
);
final _unlimitedNoPeriod = _package(
  type: PackageType.unlimited,
  days: 10,
  price: 16.5,
  cap: const DailyCap(
    dataGb: 1,
    dataMb: 1024,
    afterCap: '384 Kbps',
    perDay: false,
  ),
);
final _bestValue = _package(
  gb: 10,
  mb: 10240,
  days: 30,
  price: 9.5,
  original: 12,
  bestValue: true,
);

/// The plain text of the card's second line, without bidi isolates.
String _subtitle(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(PackageCard),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? '')
      .map((s) => s.replaceAll(RegExp('[\u2066-\u2069]'), ''))
      .map((s) => s.replaceAll('\u00A0', ' '));
  return texts.firstWhere((s) => s.contains('صالحة') || s.contains('Valid'));
}

void main() {
  group('PackageCard', () {
    testWidgets('data: "5 GB" left-to-right, validity and price', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: PackageCard(package: _fiveGb));
      final data = tester.widget<Text>(find.text('5 GB'));
      expect(data.textDirection, TextDirection.ltr);
      expect(_subtitle(tester), 'صالحة 15 يوم');
      expect(find.textContaining('6.50'), findsOneWidget);
      expect(find.byType(BestValueBadge), findsNothing);
      expect(tester.getSize(find.byType(PackageCard)).height, 72);
    });

    testWidgets('data under 1 GB shows MB', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: PackageCard(package: _halfGb),
      );
      expect(find.text('500 MB'), findsOneWidget);
      expect(_subtitle(tester), 'Valid for 7 days');
    });

    testWidgets('unlimited with period "day": "يومياً" and after_cap', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: PackageCard(package: _unlimitedDaily),
      );
      expect(find.text('غير محدودة ∞'), findsOneWidget);
      expect(
        _subtitle(tester),
        'صالحة 7 أيام • 1 GB بسرعة عالية يومياً، بعدها 512 Kbps',
      );

      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: PackageCard(package: _unlimitedDaily),
      );
      expect(
        _subtitle(tester),
        'Valid for 7 days • 1 GB high speed per day, then 512 Kbps',
      );
    });

    testWidgets('unlimited with period null: no "per day"', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: PackageCard(package: _unlimitedNoPeriod),
      );
      expect(
        _subtitle(tester),
        'صالحة 10 أيام • 1 GB بسرعة عالية، بعدها 384 Kbps',
      );
      expect(_subtitle(tester), isNot(contains('يومياً')));
    });

    testWidgets('unlimited without a cap, or without after_cap', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: Column(
          children: [
            PackageCard(package: _package(type: PackageType.unlimited)),
            PackageCard(
              package: _package(
                type: PackageType.unlimited,
                cap: const DailyCap(
                  dataGb: 2,
                  dataMb: 2048,
                  afterCap: null,
                  perDay: true,
                ),
              ),
            ),
          ],
        ),
      );
      expect(find.text('Valid for 7 days'), findsOneWidget);
      expect(
        find.textContaining('2\u00A0GB\u2069 high speed per day'),
        findsOneWidget,
      );
      expect(find.textContaining('then'), findsNothing);
    });

    testWidgets('the cap values never break in the middle', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: PackageCard(package: _unlimitedDaily),
      );
      final text = tester
          .widgetList<Text>(find.textContaining('Kbps'))
          .single
          .data!;
      expect(text, contains('512\u00A0Kbps'));
      expect(text, contains('1\u00A0GB'));
    });

    testWidgets('a data package with no amount falls back to the API name', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: PackageCard(package: _package()));
      expect(find.text('API name'), findsOneWidget);
    });

    testWidgets('best value: the gold badge, and the original price struck', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: PackageCard(package: _bestValue));
      expect(find.text('أفضل قيمة'), findsOneWidget);
      final badge = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(BestValueBadge),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((badge.decoration! as BoxDecoration).color, AppPalette.gold);
      // The badge sits above the card, inside the space the card reserves.
      final card = tester.getRect(find.byType(PackageCard));
      final pill = tester.getRect(find.byType(BestValueBadge));
      expect(pill.top, card.top);
      expect(card.height, 72 + BestValueBadge.overhang);
      // RTL: 12px in from the right edge of the card.
      expect(pill.right, closeTo(card.right - 12, 0.01));

      final struck = tester
          .widgetList<Text>(find.textContaining('12.00'))
          .single;
      expect(struck.style!.decoration, TextDecoration.lineThrough);
      expect(find.textContaining('9.50'), findsOneWidget);
    });

    testWidgets('selected: 2px accent border, tint, check icon', (
      tester,
    ) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: PackageCard(
          package: _fiveGb,
          selected: true,
          onTap: () => taps++,
        ),
      );
      final box = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, AppPalette.selectedTint);
      expect((decoration.border! as Border).top.width, 2);
      expect((decoration.border! as Border).top.color, AppPalette.accent);
      expect(find.byIcon(Symbols.check_circle), findsOneWidget);
      // The height stays the same as unselected.
      expect(tester.getSize(find.byType(PackageCard)).height, 72);
      await tester.tap(find.byType(PackageCard));
      expect(taps, 1);
    });

    testWidgets('reads as one selected item with its details', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: PackageCard(package: _bestValue, selected: true, onTap: () {}),
      );
      final node = tester.getSemantics(find.byType(PackageCard));
      expect(node.label, contains('10 GB'));
      expect(node.label, contains('Valid for 30 days'));
      expect(node.label, contains('Best value'));
      expect(node, isSemantics(isSelected: true));
      handle.dispose();
    });
  });

  group('DurationChips', () {
    final offers = PackageOffers([
      _package(gb: 1, days: 7),
      _package(gb: 3, days: 7),
      _package(gb: 5, days: 15),
      _package(gb: 10, days: 30),
      _package(gb: 20, days: 30),
    ]);

    Future<List<int?>> pump(
      WidgetTester tester, {
      int? selected,
      Locale locale = const Locale('ar'),
    }) async {
      final changes = <int?>[];
      await pumpWidgetInApp(
        tester,
        locale: locale,
        child: DurationChips(
          durations: offers.durations(PackageType.data),
          total: offers.ofType(PackageType.data).length,
          selected: selected,
          onChanged: changes.add,
        ),
      );
      return changes;
    }

    testWidgets('"All" and one chip per duration, each with its count', (
      tester,
    ) async {
      await pump(tester);
      for (final label in ['الكل', '7 أيام', '15 يوم', '30 يوم']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('(5)'), findsOneWidget);
      expect(find.text('(2)'), findsNWidgets(2));
      expect(find.text('(1)'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('(5)')).textDirection,
        TextDirection.ltr,
      );
    });

    testWidgets('the selected chip is navy with white text', (tester) async {
      await pump(tester, selected: 15);
      expect(
        tester.widget<Text>(find.text('15 يوم')).style!.color,
        AppPalette.surface,
      );
      expect(
        tester.widget<Text>(find.text('الكل')).style!.color,
        AppPalette.primary,
      );
    });

    testWidgets('tapping reports the days, or null for "All"', (tester) async {
      final changes = await pump(tester, selected: 7);
      await tester.tap(find.text('30 يوم'));
      await tester.tap(find.text('الكل'));
      expect(changes, [30, null]);
    });

    testWidgets('each chip has a 48px tap area around its 36px pill', (
      tester,
    ) async {
      await pump(tester);
      final pill = find.ancestor(
        of: find.text('7 أيام'),
        matching: find.byType(AnimatedContainer),
      );
      expect(tester.getSize(pill).height, DurationChips.height);
      final area = find.ancestor(
        of: pill,
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(area.first).height, 48);
    });

    testWidgets('reads as "7 days, 2 plans"', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, locale: const Locale('en'), selected: 7);
      expect(find.bySemanticsLabel('7 days, 2 plans'), findsOneWidget);
      expect(find.bySemanticsLabel('All, 5 plans'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('7 days, 2 plans')),
        isSemantics(isSelected: true, isButton: true),
      );
      handle.dispose();
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('package cards and duration chips, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 620) * goldenPixelRatio;
        final offers = PackageOffers([_halfGb, _fiveGb, _bestValue]);
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                children: [
                  DurationChips(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    durations: offers.durations(PackageType.data),
                    total: 3,
                    selected: null,
                    onChanged: (_) {},
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      spacing: 10,
                      children: [
                        PackageCard(package: _halfGb, selected: true),
                        PackageCard(package: _fiveGb),
                        PackageCard(package: _bestValue),
                        PackageCard(package: _unlimitedDaily),
                        PackageCard(package: _unlimitedNoPeriod),
                      ],
                    ),
                  ),
                  DurationChips(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    durations: const [
                      DurationChip(days: 3, count: 1),
                      DurationChip(days: 7, count: 1),
                      DurationChip(days: 14, count: 1),
                      DurationChip(days: 30, count: 1),
                    ],
                    total: 4,
                    selected: 7,
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
            locale: locale,
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/package_cards_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
