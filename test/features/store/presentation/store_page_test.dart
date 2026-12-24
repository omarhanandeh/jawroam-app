import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/brand/brand_assets.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/core/widgets/destination_row.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/promo_carousel.dart';
import 'package:jawroam_app/core/widgets/skeleton.dart';
import 'package:jawroam_app/core/widgets/whatsapp_fab.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/store/data/catalogue_repository.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';
import 'package:jawroam_app/features/store/presentation/store_page.dart';
import 'package:jawroam_app/features/store/presentation/widgets/store_header.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

const _offline = ApiException(errorCode: ApiErrorCode.networkError);

/// The mock catalogue, with calls that can be held or made to fail.
class _Catalogue implements CatalogueRepository {
  _Catalogue() : _mock = MockCatalogueRepository(MockFixtures());

  final MockCatalogueRepository _mock;

  /// When set, `fetchHome` returns these featured regions instead of the
  /// fixture's.
  List<Destination>? featuredRegions;

  /// While set, `fetchHome` waits for it.
  Completer<void>? holdHome;

  /// How many `fetchHome` calls fail before one succeeds.
  int homeFailures = 0;

  /// How many `fetchDestinations` calls fail before one succeeds.
  int listFailures = 0;

  int homeCalls = 0;
  final List<DestinationType> listCalls = [];

  @override
  Future<HomeData> fetchHome() async {
    homeCalls++;
    await holdHome?.future;
    if (homeFailures > 0) {
      homeFailures--;
      throw _offline;
    }
    final home = await _mock.fetchHome();
    final featured = featuredRegions;
    if (featured == null) return home;
    return HomeData(
      banners: home.banners,
      popular: home.popular,
      featuredRegions: featured,
      tabs: home.tabs,
    );
  }

  @override
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  }) async {
    listCalls.add(type);
    if (listFailures > 0) {
      listFailures--;
      throw _offline;
    }
    return _mock.fetchDestinations(type, search: search);
  }

  @override
  Future<DestinationDetails> fetchDestination(String slug) =>
      _mock.fetchDestination(slug);
}

void main() {
  late RemoteAppConfig config;
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fixtures = MockFixtures();
    config = await fixtures.data('app_config.json', RemoteAppConfig.fromJson);
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, _Catalogue)> start(
    WidgetTester tester, {
    _Catalogue? catalogue,
    MemorySessionStore? store,
    bool settle = true,
  }) async {
    // A phone-sized screen, so the whole popular list is laid out.
    tester.view.physicalSize = const Size(390, 1600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = catalogue ?? _Catalogue();
    final app = await pumpTestApp(
      tester,
      config: config,
      store: store,
      settle: settle,
      overrides: [catalogueRepositoryProvider.overrideWithValue(repo)],
    );
    return (app, repo);
  }

  /// The location on top, pushed routes included.
  String top(TestApp app) => app.router.state.uri.toString();

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('Store (01)', () {
    testWidgets('shows the header, search, banner, carousel, tabs and the '
        'popular countries', (tester) async {
      final (app, _) = await start(tester);
      expect(app.location, '/store');
      expect(find.byType(StorePage), findsOneWidget);

      // The brand: logo-ar.svg in Arabic, read out as the app's name.
      expect(find.bySemanticsLabel('جوروم'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName == BrandAssets.logoAr,
        ),
        findsOneWidget,
      );
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.bySemanticsLabel('وين بدك شريحة eSIM؟'), findsOneWidget);
      // The test phone (Pixel 8) matches no device in the mock: "unknown".
      final banner = tester.widget<CompatBanner>(find.byType(CompatBanner));
      expect(banner.variant, CompatBannerVariant.unknown);
      expect(banner.onCheck, isNotNull);
      expect(find.byType(PromoCarousel), findsOneWidget);
      expect(find.text('دول'), findsOneWidget);
      expect(find.text('مناطق'), findsOneWidget);
      expect(find.text('عالمية'), findsOneWidget);
      expect(find.text('الأكثر طلباً'), findsOneWidget);

      // home.json: 4 popular countries (6 in all) and 2 featured regions.
      expect(find.byType(DestinationRow), findsNWidgets(6));
      expect(find.text('تركيا'), findsOneWidget);
      expect(find.textContaining('Turkey'), findsNothing, reason: '01.1 only');
      expect(find.text('عرض كل الدول (\u2066+6\u2069)'), findsOneWidget);
      expect(find.byType(WhatsAppLogo), findsOneWidget);
    });

    testWidgets('shows skeletons while /home loads', (tester) async {
      final catalogue = _Catalogue()..holdHome = Completer();
      await start(tester, catalogue: catalogue, settle: false);
      // Past Splash, without settling (the skeletons pulse).
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(StorePage), findsOneWidget);
      expect(find.byType(SkeletonRow), findsWidgets);
      expect(find.byType(DestinationRow), findsNothing);
      expect(find.bySemanticsLabel('وين بدك شريحة eSIM؟'), findsOneWidget);

      catalogue.holdHome!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonRow), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(6));
    });

    testWidgets('shows an error with retry when /home fails', (tester) async {
      final catalogue = _Catalogue()..homeFailures = 1;
      await start(tester, catalogue: catalogue);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byType(DestinationRow), findsNothing);
      expect(find.byType(PromoCarousel), findsNothing);
      // Search and the compat banner don't need /home.
      expect(find.byType(CompatBanner), findsOneWidget);
      expect(catalogue.homeCalls, 1, reason: 'no automatic retry');

      await tapAndSettle(tester, find.text('جرّب مرة ثانية'));
      expect(catalogue.homeCalls, 2);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(6));
    });

    testWidgets('a failed pull to refresh keeps the Store and says so', (
      tester,
    ) async {
      final catalogue = _Catalogue();
      await start(tester, catalogue: catalogue);
      catalogue.homeFailures = 1;
      await tester.fling(
        find.byType(DestinationRow).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(catalogue.homeCalls, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(6));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('a failed refresh of the tab’s list says so too', (
      tester,
    ) async {
      final catalogue = _Catalogue();
      await start(tester, catalogue: catalogue);
      await tapAndSettle(tester, find.text('مناطق'));
      catalogue.listFailures = 1;
      await tester.fling(
        find.byType(DestinationRow).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('popular rows open the country page', (tester) async {
      final (app, _) = await start(tester);
      await tapAndSettle(tester, find.text('تركيا'));
      expect(top(app), '/store/country/turkey');
    });

    testWidgets('"Show all countries" opens 01.1 on the Countries tab', (
      tester,
    ) async {
      final (app, _) = await start(tester);
      await tapAndSettle(tester, find.text('عرض كل الدول (\u2066+6\u2069)'));
      expect(top(app), '/store/destinations?tab=countries');
    });

    testWidgets('search opens 01.1 on the current tab with its search box '
        'focused', (tester) async {
      final (app, _) = await start(tester);
      await tapAndSettle(tester, find.bySemanticsLabel('وين بدك شريحة eSIM؟'));
      expect(top(app), '/store/destinations?tab=countries&focus=search');

      await app.go('/store');
      await tapAndSettle(tester, find.text('مناطق'));
      await tapAndSettle(tester, find.bySemanticsLabel('وين بدك شريحة eSIM؟'));
      expect(top(app), '/store/destinations?tab=regions&focus=search');
    });

    testWidgets('the Regions and Global tabs list every destination of their '
        'type and open the region page', (tester) async {
      final (app, catalogue) = await start(tester);
      expect(catalogue.listCalls, isEmpty, reason: 'loaded on first view');

      await tapAndSettle(tester, find.text('مناطق'));
      expect(catalogue.listCalls, [DestinationType.region]);
      expect(find.byType(DestinationRow), findsNWidgets(3));
      expect(find.text('أوروبا'), findsOneWidget);
      expect(find.text('42 دولة'), findsOneWidget);
      expect(find.text('الأكثر طلباً'), findsNothing);
      expect(find.textContaining('عرض كل الدول'), findsNothing);
      await tapAndSettle(tester, find.text('أوروبا'));
      expect(top(app), '/store/region/europe');

      await app.go('/store');
      // The selected tab is kept.
      expect(find.text('أوروبا'), findsOneWidget);
      await tapAndSettle(tester, find.text('عالمية'));
      expect(find.byType(DestinationRow), findsOneWidget);
      await tapAndSettle(tester, find.text('عالمي'));
      expect(top(app), '/store/region/global');
    });

    testWidgets('a failed tab list shows an error with retry', (tester) async {
      final catalogue = _Catalogue()..listFailures = 1;
      await start(tester, catalogue: catalogue);
      await tapAndSettle(tester, find.text('مناطق'));
      expect(find.text('ما قدرنا نحمّل الوجهات'), findsOneWidget);
      expect(find.byType(PromoCarousel), findsOneWidget);

      await tapAndSettle(tester, find.text('جرّب مرة ثانية'));
      expect(find.text('ما قدرنا نحمّل الوجهات'), findsNothing);
      expect(find.byType(DestinationRow), findsNWidgets(3));
    });

    testWidgets('Login opens login and comes back to the Store', (
      tester,
    ) async {
      final (app, _) = await start(tester);
      await tapAndSettle(tester, find.text('تسجيل الدخول'));
      expect(top(app), '/auth/login?from=%2Fstore');
    });

    testWidgets('a signed-in user has no Login button', (tester) async {
      final store = MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user));
      await start(tester, store: store);
      expect(find.byType(StorePage), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsNothing);
      // 01a: the brand stays; the bell waits for Notifications (Post-MVP).
      expect(find.bySemanticsLabel('جوروم'), findsOneWidget);
      expect(find.byIcon(Symbols.notifications), findsNothing);
      expect(
        tester.getSize(find.byType(StoreHeader)).height,
        StoreHeader.height +
            MediaQuery.of(tester.element(find.byType(StoreHeader))).padding.top,
      );
    });

    testWidgets('the header follows signing in and out live', (tester) async {
      final (app, _) = await start(tester);
      expect(find.text('تسجيل الدخول'), findsOneWidget);

      await app.container
          .read(sessionProvider.notifier)
          .signIn(token: '7|abc', user: user);
      await tester.pumpAndSettle();
      expect(find.byType(StorePage), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsNothing);

      await app.container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(find.text('تسجيل الدخول'), findsOneWidget);
    });

    testWidgets('the compat banner links to the device check without '
        'devices_url', (tester) async {
      tester.view.physicalSize = const Size(390, 1600) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await pumpTestApp(tester);
      final banner = tester.widget<CompatBanner>(find.byType(CompatBanner));
      // The device check is native: it doesn't need the website's page.
      expect(banner.onCheck, isNotNull);
      // And no WhatsApp button without support.whatsapp_url.
      expect(find.byType(WhatsAppLogo), findsNothing);
    });

    group('featured regions', () {
      testWidgets('the Countries tab shows them under the popular countries '
          'and the link', (tester) async {
        await start(tester);
        final heading = find.text('وجهات مميزة');
        expect(heading, findsOneWidget);
        expect(
          find.bySemanticsLabel('وجهات مميزة'),
          findsOneWidget,
          reason: 'announced as a heading',
        );
        expect(
          tester
              .getSemantics(heading)
              .getSemanticsData()
              .flagsCollection
              .isHeader,
          isTrue,
        );
        final link = find.text('عرض كل الدول (\u2066+6\u2069)');
        expect(
          tester.getTopLeft(heading).dy,
          greaterThan(tester.getBottomLeft(link).dy),
          reason: 'below the popular countries and their link',
        );
        expect(find.text('أوروبا'), findsOneWidget);
        expect(find.text('42 دولة'), findsOneWidget);
        expect(find.text('عالمي'), findsOneWidget);
        expect(find.text('120 دولة'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('أوروبا')).dy,
          lessThan(tester.getTopLeft(find.text('عالمي')).dy),
          reason: 'in the server order',
        );
      });

      testWidgets('a region opens 03', (tester) async {
        final (app, _) = await start(tester);
        await tapAndSettle(tester, find.text('أوروبا'));
        expect(top(app), '/store/region/europe');
      });

      testWidgets('global opens 03 by its type', (tester) async {
        final (app, _) = await start(tester);
        await tapAndSettle(tester, find.text('عالمي'));
        expect(top(app), '/store/region/global');
      });

      testWidgets('hidden when the list is empty', (tester) async {
        await start(tester, catalogue: _Catalogue()..featuredRegions = []);
        expect(find.text('وجهات مميزة'), findsNothing);
        expect(find.text('أوروبا'), findsNothing);
        expect(find.text('الأكثر طلباً'), findsOneWidget);
        expect(find.byType(DestinationRow), findsNWidgets(4));
      });

      testWidgets('not on the Regions and Global tabs', (tester) async {
        await start(tester);
        await tapAndSettle(tester, find.text('مناطق'));
        expect(find.text('وجهات مميزة'), findsNothing);
        expect(find.text('أوروبا'), findsOneWidget, reason: 'the tab list');
        await tapAndSettle(tester, find.text('عالمية'));
        expect(find.text('وجهات مميزة'), findsNothing);
        expect(find.byType(DestinationRow), findsOneWidget);
      });

      testWidgets('right to left in Arabic: the icon is on the right', (
        tester,
      ) async {
        await start(tester);
        final context = tester.element(find.text('وجهات مميزة'));
        expect(Directionality.of(context), TextDirection.rtl);
        final row = find.ancestor(
          of: find.text('أوروبا'),
          matching: find.byType(DestinationRow),
        );
        final icon = find.descendant(
          of: row,
          matching: find.byIcon(Symbols.public),
        );
        expect(
          tester.getCenter(icon).dx,
          greaterThan(tester.getCenter(find.text('أوروبا')).dx),
        );
      });
    });

    testWidgets('works in English, left to right', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      await start(tester);
      final context = tester.element(find.byType(StorePage));
      expect(Directionality.of(context), TextDirection.ltr);
      expect(find.bySemanticsLabel('Jawroam'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SvgPicture &&
              w.bytesLoader is SvgAssetLoader &&
              (w.bytesLoader as SvgAssetLoader).assetName == BrandAssets.logo,
        ),
        findsOneWidget,
      );
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Countries'), findsOneWidget);
      expect(find.text('Most popular'), findsOneWidget);
      expect(find.text('Show all countries (\u2066+6\u2069)'), findsOneWidget);
      expect(find.text('Featured destinations'), findsOneWidget);
    });
  });
}
