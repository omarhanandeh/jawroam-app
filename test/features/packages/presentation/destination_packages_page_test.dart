import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/widgets/app_bottom_sheet.dart';
import 'package:jawroam_app/core/widgets/destination_row.dart';
import 'package:jawroam_app/core/widgets/duration_chips.dart';
import 'package:jawroam_app/core/widgets/empty_state.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/package_card.dart';
import 'package:jawroam_app/core/widgets/underline_tabs.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/presentation/destination_packages_page.dart';
import 'package:jawroam_app/features/packages/presentation/widgets/covered_countries_sheet.dart';
import 'package:jawroam_app/features/store/data/catalogue_repository.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';

/// The mock catalogue, with a page call that can be held, made to fail or
/// have its offers filtered.
class _Catalogue implements CatalogueRepository {
  _Catalogue() : _mock = MockCatalogueRepository(MockFixtures());

  final MockCatalogueRepository _mock;

  Completer<void>? hold;
  int failures = 0;
  bool Function(Package)? keep;
  int calls = 0;

  @override
  Future<HomeData> fetchHome() => _mock.fetchHome();

  @override
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  }) => _mock.fetchDestinations(type, search: search);

  @override
  Future<DestinationDetails> fetchDestination(String slug) async {
    calls++;
    await hold?.future;
    if (failures > 0) {
      failures--;
      throw const ApiException(errorCode: ApiErrorCode.networkError);
    }
    final details = await _mock.fetchDestination(slug);
    final keep = this.keep;
    if (keep == null) return details;
    return DestinationDetails(
      destination: details.destination,
      coveredCountries: details.coveredCountries,
      packages: details.packages.where(keep).toList(),
      coveringRegions: details.coveringRegions,
    );
  }
}

void main() {
  late RemoteAppConfig config;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    config = await MockFixtures().data(
      'app_config.json',
      RemoteAppConfig.fromJson,
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, _Catalogue)> open(
    WidgetTester tester,
    String location, {
    _Catalogue? catalogue,
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(390, 1600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = catalogue ?? _Catalogue();
    final app = await pumpTestApp(
      tester,
      config: config,
      overrides: [catalogueRepositoryProvider.overrideWithValue(repo)],
    );
    app.router.go(location);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
    return (app, repo);
  }

  /// The `offer_id`s of the cards on screen, then `*` and the selected one.
  List<String> cards(WidgetTester tester) {
    final list = tester.widgetList<PackageCard>(find.byType(PackageCard));
    return [
      for (final c in list) c.package.offerId,
      for (final c in list)
        if (c.selected) '*${c.package.offerId}',
    ];
  }

  /// The selected offer's `offer_id`.
  String? selected(WidgetTester tester) =>
      cards(tester).where((id) => id.startsWith('*')).firstOrNull?.substring(1);

  testWidgets('opens on Data with the first offer selected', (tester) async {
    await open(tester, '/store/country/turkey');
    expect(find.byType(DestinationPackagesPage), findsOneWidget);
    expect(find.text('باقات البيانات'), findsOneWidget);
    expect(find.text('غير محدودة'), findsOneWidget);
    expect(cards(tester), ['304', '301', '302', '303', '*304']);
    expect(find.text('متابعة • \u20662.50\u2069 د.أ'), findsOneWidget);

    // Regional plans that cover the country, and the feature icons.
    expect(find.text('باقات إقليمية بتشمل تركيا'), findsOneWidget);
    expect(find.byType(DestinationRow), findsNWidgets(2));
    expect(find.text('تثبيت بـ QR'), findsOneWidget);
    expect(find.text('دعم واتساب 24/7'), findsOneWidget);
    expect(find.text('تفعيل أول ما توصل'), findsOneWidget);
  });

  testWidgets('a best value card shows 12px under the card above', (
    tester,
  ) async {
    await open(tester, '/store/country/turkey');
    final above = tester.getRect(find.byKey(const ValueKey('302')));
    final badgeCard = find.byKey(const ValueKey('303'));
    // The card's box, under the room it keeps for the badge.
    final box = tester.getRect(
      find
          .descendant(of: badgeCard, matching: find.byType(AnimatedContainer))
          .first,
    );
    expect(box.top - above.bottom, DestinationPackagesPage.badgeCardGap);

    // Plain cards stay 10px apart.
    final first = tester.getRect(find.byKey(const ValueKey('304')));
    final second = tester.getRect(find.byKey(const ValueKey('301')));
    expect(second.top - first.bottom, DestinationPackagesPage.cardGap);
  });

  testWidgets('selecting, filtering and switching tabs update the CTA', (
    tester,
  ) async {
    await open(tester, '/store/country/turkey');

    await tester.tap(find.byKey(const ValueKey('302')));
    await tester.pumpAndSettle();
    expect(selected(tester), '302');
    expect(find.text('متابعة • \u20669.00\u2069 د.أ'), findsOneWidget);

    // Turkey's `filter_by` is volume: the Data chips are amounts. "5 GB
    // (1)": only that offer, now selected.
    final chip = find.descendant(
      of: find.byType(DurationChips),
      matching: find.text(ltrIsolate('5 GB')),
    );
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(cards(tester), ['303', '*303']);
    expect(find.text('متابعة • \u206613.50\u2069 د.أ'), findsOneWidget);

    await tester.tap(find.text('غير محدودة'));
    await tester.pumpAndSettle();
    expect(cards(tester), ['318:3', '318:7', '318:14', '318:30', '*318:3']);

    // Back on Data, the offer picked there is still selected.
    await tester.tap(find.text('باقات البيانات'));
    await tester.pumpAndSettle();
    expect(selected(tester), '303');
    expect(find.byType(PackageCard), findsNWidgets(4), reason: 'All again');
  });

  testWidgets('filter_by volume: Data chips by amount, Unlimited by days', (
    tester,
  ) async {
    await open(tester, '/store/country/turkey');
    String labels() => [
      for (final t in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(DurationChips),
          matching: find.byType(Text),
        ),
      ))
        stripBidiMarks(t.data ?? ''),
    ].join(' | ');
    // "الكل" keeps its count; a data amount shows alone, with no count.
    expect(labels(), 'الكل | (4) | 512 MB | 1 GB | 3 GB | 5 GB');
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(ltrIsolate('1 GB')), findsOneWidget);
    handle.dispose();

    // Duration chips keep their counts.
    await tester.tap(find.text('غير محدودة'));
    await tester.pumpAndSettle();
    expect(
      labels(),
      'الكل | (4) | 3 أيام | (1) | 7 أيام | (1) | 14 يوم | (1) | 30 يوم | (1)',
    );
  });

  testWidgets('?package_id= preselects that package on its tab', (
    tester,
  ) async {
    await open(tester, '/store/country/turkey?package_id=318');
    expect(cards(tester), ['318:3', '318:7', '318:14', '318:30', '*318:3']);

    await open(tester, '/store/country/turkey?package_id=303');
    expect(selected(tester), '303');

    await open(tester, '/store/country/turkey?package_id=999');
    expect(selected(tester), '304');
  });

  testWidgets('Continue opens checkout with package_id, days and slug', (
    tester,
  ) async {
    final (app, _) = await open(tester, '/store/country/turkey');
    await tester.tap(find.text('غير محدودة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('318:7')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('متابعة •'));
    await tester.pumpAndSettle();
    // Checkout needs sign-in: guests go to login and come back there.
    expect(
      app.router.state.uri.toString(),
      AppRoutes.loginLocation(
        from: '/checkout?package_id=318&days=7&slug=turkey',
      ),
    );
  });

  testWidgets('a tab with no packages is hidden', (tester) async {
    final catalogue = _Catalogue()..keep = (p) => p.isUnlimited;
    await open(tester, '/store/country/turkey', catalogue: catalogue);
    final tabs = tester.widget<UnderlineTabs>(find.byType(UnderlineTabs));
    expect(tabs.labels, ['غير محدودة']);
    expect(selected(tester), '318:3');
  });

  testWidgets('no packages: an empty state and no CTA', (tester) async {
    final catalogue = _Catalogue()..keep = (_) => false;
    await open(tester, '/store/country/turkey', catalogue: catalogue);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(UnderlineTabs), findsNothing);
    expect(find.textContaining('متابعة'), findsNothing);
  });

  testWidgets('loading, then an error with retry', (tester) async {
    final catalogue = _Catalogue()
      ..hold = Completer()
      ..failures = 1;
    await open(
      tester,
      '/store/country/turkey',
      catalogue: catalogue,
      settle: false,
    );
    expect(find.bySemanticsLabel('جاري التحميل'), findsOneWidget);
    expect(find.byType(PackageCard), findsNothing);

    catalogue.hold!.complete();
    catalogue.hold = null;
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.textContaining('متابعة'), findsNothing);

    await tester.tap(find.text('جرّب مرة ثانية'));
    await tester.pumpAndSettle();
    expect(catalogue.calls, 2);
    expect(find.byType(PackageCard), findsNWidgets(4));
  });

  testWidgets('a failed pull to refresh keeps the packages and says so', (
    tester,
  ) async {
    final (_, catalogue) = await open(tester, '/store/country/turkey');
    final before = cards(tester);
    catalogue.failures = 1;
    await tester.fling(
      find.byType(PackageCard).first,
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(catalogue.calls, 2);
    expect(tester.takeException(), isNull);
    expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
    expect(cards(tester), before);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('an unknown slug shows the error', (tester) async {
    await open(tester, '/store/country/nowhere');
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('works in English', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    tester.view.physicalSize = const Size(390, 1600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final app = await pumpTestApp(tester, config: config);
    await app.go('/store/country/turkey');
    expect(find.text('Data plans'), findsOneWidget);
    expect(find.text('Unlimited'), findsOneWidget);
    expect(find.text('Continue • \u20662.50\u2069 JOD'), findsOneWidget);
    expect(find.text('Turkey'), findsWidgets, reason: 'top bar and hero');
    expect(find.text('Regional plans that include Turkey'), findsOneWidget);
    expect(find.text('Europe'), findsOneWidget);
  });

  group('region (03)', () {
    testWidgets('shows the covered countries, no covering regions', (
      tester,
    ) async {
      await open(tester, '/store/region/europe');
      expect(find.byType(DestinationPackagesPage), findsOneWidget);
      expect(find.byType(CoveredCountriesButton), findsOneWidget);
      expect(find.text('الدول المشمولة (42)'), findsOneWidget);
      expect(find.text('+37'), findsOneWidget, reason: '5 flags shown');
      expect(find.textContaining('باقات إقليمية'), findsNothing);
      expect(find.byType(DestinationRow), findsNothing);
      expect(cards(tester), ['401', '402', '*401']);
    });

    testWidgets('a country page has no covered-countries button', (
      tester,
    ) async {
      await open(tester, '/store/country/turkey');
      expect(find.byType(CoveredCountriesButton), findsNothing);
    });

    testWidgets('the Unlimited tab has duration chips that filter', (
      tester,
    ) async {
      await open(tester, '/store/region/europe');
      await tester.tap(find.text('غير محدودة'));
      await tester.pumpAndSettle();
      final chips = tester.widget<DurationChips>(find.byType(DurationChips));
      expect([for (final c in chips.chips) c.value], [3, 7, 10, 14, 30]);
      expect(chips.total, 5);
      expect(cards(tester), [
        '460:3',
        '460:7',
        '450:10',
        '460:14',
        '460:30',
        '*460:3',
      ]);

      await tester.ensureVisible(find.text('14 يوم'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('14 يوم'));
      await tester.pumpAndSettle();
      expect(cards(tester), ['460:14', '*460:14']);
      expect(find.text('متابعة • \u206632.00\u2069 د.أ'), findsOneWidget);
    });

    testWidgets('the button opens the sheet, and its search filters', (
      tester,
    ) async {
      await open(tester, '/store/region/europe');
      await tester.tap(find.byType(CoveredCountriesButton));
      await tester.pumpAndSettle();
      final sheet = find.byType(CoveredCountriesSheet);
      expect(sheet, findsOneWidget);
      // The title in the sheet, and the button under it.
      expect(find.text('الدول المشمولة (42)'), findsNWidgets(2));
      expect(
        find.descendant(of: sheet, matching: find.text('ألمانيا')),
        findsOneWidget,
      );

      // "المانيا" without the hamza still finds ألمانيا.
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'المانيا',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sheet, matching: find.text('ألمانيا')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('فرنسا')),
        findsNothing,
      );

      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'زززز',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('ما لقينا دولة بهالاسم'), findsOneWidget);

      await tester.tap(
        find
            .descendant(
              of: find.byType(AppBottomSheet),
              matching: find.byIcon(Symbols.close),
            )
            .first, // The second one clears the search.
      );
      await tester.pumpAndSettle();
      expect(find.byType(CoveredCountriesSheet), findsNothing);
    });

    testWidgets('works in English', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      tester.view.physicalSize = const Size(390, 1600) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final app = await pumpTestApp(tester, config: config);
      await app.go('/store/region/europe');
      expect(find.text('Covered countries (42)'), findsOneWidget);
      await tester.tap(find.byType(CoveredCountriesButton));
      await tester.pumpAndSettle();
      expect(find.text('Germany'), findsOneWidget);
      expect(find.text('Search for a country'), findsOneWidget);
    });
  });
}
