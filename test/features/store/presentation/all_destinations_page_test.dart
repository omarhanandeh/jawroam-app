import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/widgets/destination_row.dart';
import 'package:jawroam_app/core/widgets/empty_state.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/skeleton.dart';
import 'package:jawroam_app/core/widgets/whatsapp_fab.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/store/data/catalogue_repository.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';
import 'package:jawroam_app/features/store/presentation/all_destinations_controller.dart';
import 'package:jawroam_app/features/store/presentation/all_destinations_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';

/// The mock catalogue, with list calls that can be held or made to fail.
class _Catalogue implements CatalogueRepository {
  _Catalogue() : _mock = MockCatalogueRepository(MockFixtures());

  final MockCatalogueRepository _mock;

  /// While set, `fetchDestinations` waits for it.
  Completer<void>? hold;

  /// How many `fetchDestinations` calls fail before one succeeds.
  int failures = 0;

  final List<(DestinationType, String?)> calls = [];

  @override
  Future<HomeData> fetchHome() => _mock.fetchHome();

  @override
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  }) async {
    calls.add((type, search));
    await hold?.future;
    if (failures > 0) {
      failures--;
      throw const ApiException(errorCode: ApiErrorCode.networkError);
    }
    return _mock.fetchDestinations(type, search: search);
  }

  @override
  Future<DestinationDetails> fetchDestination(String slug) =>
      _mock.fetchDestination(slug);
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

  /// Starts the app and opens [location].
  Future<(TestApp, _Catalogue)> open(
    WidgetTester tester,
    String location, {
    _Catalogue? catalogue,
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(390, 1200) * 2;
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

  String top(TestApp app) => app.router.state.uri.toString();

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  bool searchFocused(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

  group('AllDestinationsArgs.fromQuery', () {
    test('reads ?tab= and ?focus=', () {
      AllDestinationsArgs args(Map<String, String> q) =>
          AllDestinationsArgs.fromQuery(q);
      expect(args({}).tab, DestinationType.country);
      expect(args({'tab': 'countries'}).tab, DestinationType.country);
      expect(args({'tab': 'regions'}).tab, DestinationType.region);
      expect(args({'tab': 'global'}).tab, DestinationType.global);
      expect(args({'tab': 'region'}).tab, DestinationType.country);
      expect(args({}).focusSearch, isFalse);
      expect(args({'focus': 'search'}).focusSearch, isTrue);
      expect(args({'focus': 'other'}).focusSearch, isFalse);
    });
  });

  test('capDestinationSearch cuts at 50 code points', () {
    expect(capDestinationSearch('turkey'), 'turkey');
    expect(capDestinationSearch('a' * 50), 'a' * 50);
    expect(capDestinationSearch('ت' * 80), 'ت' * 50);
    // Counted as the server does, not in UTF-16 units; no half emoji.
    expect(capDestinationSearch('😀' * 60), '😀' * 50);
    expect(capDestinationSearch('${'a' * 49} bcd'), 'a' * 49);
  });

  group('All destinations (01.1)', () {
    testWidgets('opens on Countries with every country and a count line', (
      tester,
    ) async {
      final (_, catalogue) = await open(tester, '/store/destinations');
      expect(find.byType(AllDestinationsPage), findsOneWidget);
      expect(find.text('كل الوجهات'), findsOneWidget);
      expect(find.text('ابحث عن وجهة...'), findsOneWidget);
      expect(find.text('6 دول'), findsOneWidget);
      expect(find.byType(DestinationRow), findsNWidgets(6));
      // Popular countries carry the badge here (not on the Store).
      expect(find.text('الأكثر طلباً'), findsNWidgets(4));
      expect(find.byType(WhatsAppLogo), findsOneWidget);
      expect(catalogue.calls, [(DestinationType.country, '')]);
      expect(searchFocused(tester), isFalse);
      // The English name is the second line, as in Stitch.
      expect(find.text('\u2068Turkey\u2069'), findsOneWidget);
      expect(find.text('\u2068Thailand\u2069'), findsOneWidget);
    });

    testWidgets('?tab= opens the matching tab', (tester) async {
      await open(tester, '/store/destinations?tab=regions');
      expect(find.text('3 مناطق'), findsOneWidget);
      expect(find.text('أوروبا'), findsOneWidget);
      expect(find.text('\u2068Europe\u2069 • 42 دولة'), findsOneWidget);
      expect(find.byType(DestinationRow), findsNWidgets(3));

      await open(tester, '/store/destinations?tab=global');
      expect(find.text('باقة عالمية واحدة'), findsOneWidget);
      expect(find.text('عالمي'), findsOneWidget);

      await open(tester, '/store/destinations?tab=nonsense');
      expect(find.text('6 دول'), findsOneWidget);
    });

    testWidgets('?focus=search focuses the search box', (tester) async {
      await open(tester, '/store/destinations?tab=countries&focus=search');
      expect(searchFocused(tester), isTrue);
    });

    testWidgets('the Store search opens 01.1 with the search focused', (
      tester,
    ) async {
      final (app, _) = await open(tester, '/store');
      await tester.tap(find.bySemanticsLabel('وين بدك شريحة eSIM؟'));
      await tester.pumpAndSettle();
      expect(top(app), '/store/destinations?tab=countries&focus=search');
      expect(find.byType(AllDestinationsPage), findsOneWidget);
      expect(searchFocused(tester), isTrue);

      // Back returns to the Store.
      await tester.tap(find.byTooltip('رجوع').last);
      await tester.pumpAndSettle();
      expect(top(app), '/store');
    });

    testWidgets('searching filters the tab and updates the count', (
      tester,
    ) async {
      final (_, catalogue) = await open(tester, '/store/destinations');
      await search(tester, 'تركيا');
      expect(catalogue.calls.last, (DestinationType.country, 'تركيا'));
      expect(find.byType(DestinationRow), findsOneWidget);
      expect(find.text('تركيا'), findsNWidgets(2), reason: 'field and row');
      expect(find.text('دولة واحدة'), findsOneWidget);

      // The other-language name matches too.
      await search(tester, 'thai');
      expect(catalogue.calls.last, (DestinationType.country, 'thai'));
      expect(find.text('تايلاند'), findsOneWidget);
      expect(find.byType(DestinationRow), findsOneWidget);

      await search(tester, '');
      expect(find.byType(DestinationRow), findsNWidgets(6));
    });

    testWidgets('a long paste is cut to the API’s 50 characters', (
      tester,
    ) async {
      final (_, repo) = await open(tester, '/store/destinations');
      await search(tester, 'تركيا ' * 40);
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text.characters.length, 50);
      final sent = repo.calls.last.$2!;
      expect(sent.runes.length, lessThanOrEqualTo(50));
      expect(sent, startsWith('تركيا تركيا'));
      expect(find.byType(ErrorView), findsNothing);
    });

    testWidgets('no results links to the other tabs and keeps the search', (
      tester,
    ) async {
      final (_, catalogue) = await open(tester, '/store/destinations');
      await search(tester, 'europe');
      expect(find.byType(DestinationRow), findsNothing);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('ما لقينا نتيجة'), findsOneWidget);
      expect(find.text('جرّب تبحث بتاب ثاني'), findsOneWidget);
      expect(find.text('0 دولة'), findsOneWidget);
      final links = find.descendant(
        of: find.byType(EmptyState),
        matching: find.byType(InkWell),
      );
      expect(links, findsNWidgets(2));

      // "مناطق" is both a tab and a link: tap the link.
      await tester.tap(
        find.descendant(
          of: find.byType(EmptyState),
          matching: find.text('مناطق'),
        ),
      );
      await tester.pumpAndSettle();
      expect(catalogue.calls.last, (DestinationType.region, 'europe'));
      expect(find.text('أوروبا'), findsOneWidget);
      expect(find.text('منطقة واحدة'), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);
    });

    testWidgets('rows open the country or region page', (tester) async {
      final (app, _) = await open(tester, '/store/destinations');
      await tester.tap(find.text('تايلاند'));
      await tester.pumpAndSettle();
      expect(top(app), '/store/country/thailand');

      await app.go('/store/destinations?tab=regions');
      await tester.tap(find.text('أوروبا'));
      await tester.pumpAndSettle();
      expect(top(app), '/store/region/europe');
    });

    testWidgets('shows skeletons while loading', (tester) async {
      final catalogue = _Catalogue()..hold = Completer();
      await open(
        tester,
        '/store/destinations',
        catalogue: catalogue,
        settle: false,
      );
      expect(find.byType(SkeletonRow), findsWidgets);
      expect(find.byType(DestinationRow), findsNothing);

      catalogue.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonRow), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(6));
    });

    testWidgets('shows an error with retry', (tester) async {
      final catalogue = _Catalogue()..failures = 1;
      await open(tester, '/store/destinations', catalogue: catalogue);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byType(DestinationRow), findsNothing);
      expect(catalogue.calls, hasLength(1), reason: 'no automatic retry');

      await tester.tap(find.text('جرّب مرة ثانية'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(6));
    });

    testWidgets('works in English, left to right', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      await open(tester, '/store/destinations?tab=regions');
      final context = tester.element(find.byType(AllDestinationsPage));
      expect(Directionality.of(context), TextDirection.ltr);
      expect(find.text('All destinations'), findsOneWidget);
      expect(find.text('Search for a destination…'), findsOneWidget);
      expect(find.text('3 regions'), findsOneWidget);
      // The mock answers in Arabic; name_alt still shows as the second line.
      expect(find.textContaining('Europe'), findsOneWidget);
      expect(find.text('Regions'), findsOneWidget);
    });
  });
}
