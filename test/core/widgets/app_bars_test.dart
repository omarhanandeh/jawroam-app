import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/app_bottom_tab_bar.dart';
import 'package:jawroam_app/core/widgets/app_top_bar.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/widget_test_app.dart';

/// A pushed screen with an [AppTopBar], above a root screen.
Future<void> pumpPushed(
  WidgetTester tester, {
  required Locale locale,
  required AppTopBar bar,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: AppTheme.light(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(appBar: bar, body: const SizedBox()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

// Whether the back arrow is drawn mirrored: Symbols.arrow_back mirrors itself
// in RTL (matchTextDirection), and any flip Transform above it adds one more.
bool _flipped(WidgetTester tester) {
  final finder = find.byIcon(Symbols.arrow_back);
  final flips = tester
      .widgetList<Transform>(
        find.ancestor(of: finder, matching: find.byType(Transform)),
      )
      .where((t) => t.transform.storage[0] < 0)
      .length;
  final rtl = Directionality.of(tester.element(finder)) == TextDirection.rtl;
  final self = Symbols.arrow_back.matchTextDirection && rtl ? 1 : 0;
  return (flips + self).isOdd;
}

void main() {
  group('AppTopBar', () {
    testWidgets('RTL: back on the right, arrow points right, pops', (
      tester,
    ) async {
      await pumpPushed(
        tester,
        locale: const Locale('ar'),
        bar: const AppTopBar(title: 'طلباتي'),
      );
      final bar = tester.getRect(find.byType(AppTopBar));
      expect(bar.height, 56);
      final back = tester.getCenter(find.byType(AppBackButton));
      expect(back.dx, greaterThan(bar.center.dx));
      expect(_flipped(tester), isTrue);
      expect(tester.getSize(find.byType(AppBackButton)), const Size(48, 48));

      // Centred title, 18/700 in text-primary.
      expect(tester.getCenter(find.text('طلباتي')).dx, bar.center.dx);
      final title = tester.widget<Text>(find.text('طلباتي'));
      expect(title.style?.fontSize, 18);
      expect(title.style?.fontWeight, FontWeight.w700);
      expect(title.style?.color, AppPalette.textPrimary);

      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('LTR: back on the left, arrow not flipped', (tester) async {
      await pumpPushed(
        tester,
        locale: const Locale('en'),
        bar: const AppTopBar(title: 'My orders'),
      );
      final bar = tester.getRect(find.byType(AppTopBar));
      expect(
        tester.getCenter(find.byType(AppBackButton)).dx,
        lessThan(bar.center.dx),
      );
      expect(_flipped(tester), isFalse);
    });

    testWidgets('no back button on a root route', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const SizedBox(
          height: 56,
          width: 400,
          child: AppTopBar(title: 'x'),
        ),
      );
      expect(find.byType(AppBackButton), findsNothing);
    });

    testWidgets('subtitle (order number) is muted and LTR; actions at end', (
      tester,
    ) async {
      await pumpPushed(
        tester,
        locale: const Locale('ar'),
        bar: AppTopBar(
          title: 'تفاصيل الطلب',
          subtitle: '#JR-94855',
          actions: [TextButton(onPressed: () {}, child: const Text('EN'))],
        ),
      );
      final subtitle = tester.widget<Text>(find.text('#JR-94855'));
      expect(subtitle.textDirection, TextDirection.ltr);
      expect(subtitle.style?.color, AppPalette.textMuted);
      expect(subtitle.style?.fontSize, 12);
      // In RTL the end side is the left.
      expect(
        tester.getCenter(find.text('EN')).dx,
        lessThan(tester.getCenter(find.text('تفاصيل الطلب')).dx),
      );
    });

    testWidgets('onBack overrides popping', (tester) async {
      var backs = 0;
      await pumpPushed(
        tester,
        locale: const Locale('en'),
        bar: AppTopBar(title: 'x', onBack: () => backs++),
      );
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(backs, 1);
      expect(find.text('open'), findsNothing);
    });

    testWidgets('tabRoot: 64px, title on the start side, no back', (
      tester,
    ) async {
      await pumpPushed(
        tester,
        locale: const Locale('ar'),
        bar: const AppTopBar.tabRoot(title: 'حسابي'),
      );
      final bar = tester.getRect(find.byType(AppTopBar));
      expect(bar.height, 64);
      expect(find.byType(AppBackButton), findsNothing);
      // RTL start = right, 16px from the edge.
      expect(tester.getTopRight(find.text('حسابي')).dx, bar.right - 16);
    });

    testWidgets('frosted is translucent and blurred', (tester) async {
      await pumpPushed(
        tester,
        locale: const Locale('ar'),
        bar: const AppTopBar(title: 'x', frosted: true),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
    });
  });

  group('AppBottomTabBar', () {
    const items = [
      AppTabItem(icon: Symbols.travel_explore, label: 'المتجر'),
      AppTabItem(icon: Symbols.sim_card, label: 'شرائحي'),
      AppTabItem(icon: Symbols.person, label: 'حسابي'),
    ];

    Future<List<int>> pumpBar(
      WidgetTester tester, {
      int current = 1,
      Locale locale = const Locale('ar'),
    }) async {
      final taps = <int>[];
      await pumpWidgetInApp(
        tester,
        locale: locale,
        bottomBar: AppBottomTabBar(
          items: items,
          currentIndex: current,
          onTap: taps.add,
        ),
      );
      return taps;
    }

    testWidgets('active tab: secondary, bold, filled icon, 16×4 pill', (
      tester,
    ) async {
      await pumpBar(tester);

      final active = tester.widget<Icon>(find.byIcon(Symbols.sim_card));
      expect(active.color, AppPalette.secondary);
      expect(active.fill, 1);
      final label = tester.widget<Text>(find.text('شرائحي'));
      expect(label.style?.color, AppPalette.secondary);
      expect(label.style?.fontWeight, FontWeight.w700);
      expect(label.style?.fontSize, 10);

      final inactive = tester.widget<Icon>(find.byIcon(Symbols.person));
      expect(inactive.color, AppPalette.textMuted);
      expect(inactive.fill, 0);

      final pill = find.byKey(const ValueKey('activeTabIndicator'));
      expect(pill, findsOneWidget);
      expect(tester.getSize(pill), const Size(16, 4));
      expect(
        tester.getCenter(pill).dx,
        closeTo(tester.getCenter(find.text('شرائحي')).dx, 0.01),
      );
    });

    testWidgets('64px high plus the safe area', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 102);
      addTearDown(tester.view.resetPadding);
      await pumpBar(tester);
      expect(
        tester.getSize(find.byType(AppBottomTabBar)).height,
        64 + 102 / tester.view.devicePixelRatio,
      );
    });

    testWidgets('RTL puts the first tab on the right; taps report index', (
      tester,
    ) async {
      final taps = await pumpBar(tester);
      expect(
        tester.getCenter(find.text('المتجر')).dx,
        greaterThan(tester.getCenter(find.text('حسابي')).dx),
      );
      await tester.tap(find.text('حسابي'));
      await tester.tap(find.text('المتجر'));
      expect(taps, [2, 0]);
    });

    testWidgets('LTR puts the first tab on the left', (tester) async {
      await pumpBar(tester, locale: const Locale('en'));
      expect(
        tester.getCenter(find.text('المتجر')).dx,
        lessThan(tester.getCenter(find.text('حسابي')).dx),
      );
    });

    testWidgets('semantics mark the selected tab', (tester) async {
      await pumpBar(tester);
      expect(
        tester.getSemantics(find.text('شرائحي')),
        matchesSemantics(
          label: 'شرائحي',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
    });
  });
}
