import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/promo_carousel.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/domain/home_data.dart';
import 'package:jawroam_app/features/store/presentation/widgets/store_banner_carousel.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

/// An image that never loads, so tests don't touch the network.
class _PendingImage extends ImageProvider<_PendingImage> {
  const _PendingImage();

  @override
  Future<_PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_PendingImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

HomeBanner _banner(int id, Map<String, dynamic>? link) => HomeBanner.fromJson({
  'id': id,
  'title': 'Banner $id',
  'image_url': 'https://jawroam.com/storage/banners/$id.jpg',
  'link': link,
});

/// A router with the carousel at `/` and a page for every destination route
/// that shows its location.
GoRouter _router(Widget home) => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: home),
      ),
    ),
    for (final path in [
      '/store/country/:slug',
      '/store/region/:slug',
      '/link/destination/:slug',
      '/esims',
      '/esims/:id',
      '/checkout/pending/:orderId',
    ])
      GoRoute(
        path: path,
        builder: (_, state) => Scaffold(body: Text('page ${state.uri}')),
      ),
  ],
);

Future<GoRouter> _pumpBanners(
  WidgetTester tester,
  List<HomeBanner> banners, {
  Future<bool> Function(Uri uri, LaunchMode mode)? launcher,
}) async {
  final router = _router(
    StoreBannerCarousel(banners: banners, launcher: launcher),
  );
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      locale: const Locale('en'),
      theme: AppTheme.light(const Locale('en')),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
  await tester.pump();
  return router;
}

/// The location on top, pushed routes included.
String _location(GoRouter router) => router.state.uri.toString();

Future<void> _tapSlide(WidgetTester tester) async {
  await tester.tap(find.byType(ClipRRect).first);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => promoImageProvider = (_) => const _PendingImage());
  tearDown(() => promoImageProvider = CachedNetworkImageProvider.new);

  late List<HomeBanner> fixture;
  setUpAll(() async {
    final body = await MockFixtures().load('home.json');
    fixture = HomeData.fromJson(body['data'] as Map<String, dynamic>).banners;
  });

  HomeBanner ofType(BannerLinkType type) =>
      fixture.firstWhere((b) => b.link.type == type);

  test('home.json has one banner of each link type', () {
    expect(
      fixture.map((b) => b.link.type).toSet(),
      BannerLinkType.values.toSet(),
    );
  });

  group('bannerLinkLocation', () {
    test('the home.json banners', () {
      expect(
        {
          for (final banner in fixture)
            banner.link.type: bannerLinkLocation(banner.link),
        },
        {
          BannerLinkType.none: null,
          BannerLinkType.url: null,
          BannerLinkType.country: '/store/country/turkey',
          BannerLinkType.region: '/store/region/europe',
          BannerLinkType.package: '/store/country/turkey?package_id=303',
        },
      );
    });

    test('the page follows link.destination.type, not link.type', () {
      final package = BannerLink.fromJson({
        'type': 'package',
        'value': '77',
        'destination': {'slug': 'europe', 'type': 'region'},
      });
      expect(bannerLinkLocation(package), '/store/region/europe?package_id=77');

      final global = BannerLink.fromJson({
        'type': 'region',
        'value': 'global',
        'destination': {'slug': 'global', 'type': 'global'},
      });
      expect(bannerLinkLocation(global), '/store/region/global');
      expect(global.destination!.type, DestinationType.global);
    });

    test('a link without its destination leads nowhere', () {
      for (final type in ['country', 'region', 'package']) {
        expect(
          bannerLinkLocation(
            BannerLink.fromJson({
              'type': type,
              'value': '5',
              'destination': null,
            }),
          ),
          isNull,
          reason: type,
        );
      }
    });

    test('a package id that is not a number opens the page without a '
        'preselection', () {
      final link = BannerLink.fromJson({
        'type': 'package',
        'value': 'abc',
        'destination': {'slug': 'turkey', 'type': 'country'},
      });
      expect(bannerLinkLocation(link), '/store/country/turkey');
    });

    test('slugs are encoded', () {
      final link = BannerLink.fromJson({
        'type': 'country',
        'value': 'x',
        'destination': {'slug': 'côte d’ivoire', 'type': 'country'},
      });
      expect(
        bannerLinkLocation(link),
        '/store/country/c%C3%B4te%20d%E2%80%99ivoire',
      );
    });
  });

  group('bannerUrlLocation', () {
    String? of(String? url, {String type = 'url'}) => bannerUrlLocation(
      BannerLink.fromJson({'type': type, 'value': url, 'destination': null}),
    );

    test('a jawroam.com page with a screen maps like an App Link', () {
      expect(
        of('https://jawroam.com/en/esim/turkey?package=303'),
        '/link/destination/turkey?package_id=303',
      );
      expect(of(' https://www.jawroam.com/ar/account/orders/12 '), '/esims/12');
      expect(
        of('https://jawroam.com/ar/checkout/cliq/9'),
        '/checkout/pending/9',
      );
    });

    test('anything else is left to the browser', () {
      expect(of('https://jawroam.com/ar/how-it-works'), isNull);
      expect(of('https://example.com/en/esim/turkey'), isNull);
      expect(of('/en/esim/turkey'), isNull);
      expect(of(null), isNull);
      // Only `url` banners.
      expect(of('https://jawroam.com/en/esim/turkey', type: 'none'), isNull);
    });
  });

  group('tapping a website url banner', () {
    HomeBanner url(String value) =>
        _banner(9, {'type': 'url', 'value': value, 'destination': null});

    Future<bool Function()> pump(
      WidgetTester tester,
      HomeBanner banner,
      void Function(GoRouter) check,
    ) async {
      var launched = false;
      final router = await _pumpBanners(tester, [
        banner,
      ], launcher: (_, _) async => launched = true);
      await _tapSlide(tester);
      check(router);
      return () => launched;
    }

    testWidgets('a destination page opens in the app, pushed', (tester) async {
      final launched = await pump(
        tester,
        url('https://jawroam.com/en/esim/turkey?package=303'),
        (router) {
          expect(_location(router), '/link/destination/turkey?package_id=303');
          expect(router.canPop(), isTrue);
        },
      );
      expect(launched(), isFalse);
    });

    testWidgets('an order switches to the eSIMs tab', (tester) async {
      final launched = await pump(
        tester,
        url('https://jawroam.com/ar/account/orders/12'),
        (router) => expect(_location(router), '/esims/12'),
      );
      expect(launched(), isFalse);
    });

    testWidgets('a website page without a screen opens the browser', (
      tester,
    ) async {
      final launched = await pump(
        tester,
        url('https://jawroam.com/ar/about'),
        (router) => expect(_location(router), '/'),
      );
      expect(launched(), isTrue);
    });
  });

  group('tapping a home.json banner', () {
    testWidgets('country opens the country page', (tester) async {
      final router = await _pumpBanners(tester, [
        ofType(BannerLinkType.country),
      ]);
      await _tapSlide(tester);
      expect(_location(router), '/store/country/turkey');
      expect(find.text('page /store/country/turkey'), findsOneWidget);
    });

    testWidgets('region opens the region page', (tester) async {
      final router = await _pumpBanners(tester, [
        ofType(BannerLinkType.region),
      ]);
      await _tapSlide(tester);
      expect(_location(router), '/store/region/europe');
    });

    testWidgets('package opens its destination with package_id', (
      tester,
    ) async {
      final router = await _pumpBanners(tester, [
        ofType(BannerLinkType.package),
      ]);
      await _tapSlide(tester);
      expect(_location(router), '/store/country/turkey?package_id=303');
      // Pushed, so back returns to the Store.
      expect(router.canPop(), isTrue);
    });

    testWidgets('url opens the browser', (tester) async {
      final opened = <(Uri, LaunchMode)>[];
      final router = await _pumpBanners(
        tester,
        [ofType(BannerLinkType.url)],
        launcher: (uri, mode) async {
          opened.add((uri, mode));
          return true;
        },
      );
      await _tapSlide(tester);
      expect(opened, [
        (
          Uri.parse('https://jawroam.com/ar/how-it-works'),
          LaunchMode.externalApplication,
        ),
      ]);
      expect(_location(router), '/');
      expect(find.text('Couldn’t open the link'), findsNothing);
    });

    testWidgets('a url that cannot be opened shows a toast', (tester) async {
      await _pumpBanners(tester, [
        ofType(BannerLinkType.url),
      ], launcher: (_, _) async => false);
      await _tapSlide(tester);
      expect(find.text('Couldn’t open the link'), findsOneWidget);
    });

    testWidgets('a url of another scheme is never opened', (tester) async {
      final base = ofType(BannerLinkType.url);
      for (final url in [
        'intent://scan/#Intent;scheme=zxing;package=com.evil;end',
        'sms:+962790000000?body=hi',
        'evilapp://open',
      ]) {
        var launched = false;
        await _pumpBanners(tester, [
          HomeBanner(
            id: base.id,
            title: base.title,
            imageUrl: base.imageUrl,
            link: BannerLink(
              type: BannerLinkType.url,
              value: url,
              destination: null,
            ),
          ),
        ], launcher: (_, _) async => launched = true);
        await _tapSlide(tester);
        expect(launched, isFalse, reason: url);
        expect(find.text('Couldn’t open the link'), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 3));
      }
    });

    testWidgets('none does nothing', (tester) async {
      var launched = false;
      final router = await _pumpBanners(tester, [
        ofType(BannerLinkType.none),
      ], launcher: (_, _) async => launched = true);
      await _tapSlide(tester);
      expect(_location(router), '/');
      expect(launched, isFalse);
    });
  });

  testWidgets('banners that lead nowhere are not buttons', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpBanners(tester, [
      _banner(1, {'type': 'none', 'value': null, 'destination': null}),
      _banner(2, {'type': 'country', 'value': 'x', 'destination': null}),
      _banner(3, {'type': 'url', 'value': null, 'destination': null}),
      _banner(4, {
        'type': 'country',
        'value': 'turkey',
        'destination': {'slug': 'turkey', 'type': 'country'},
      }),
    ]);
    // Only the slide in view is in the semantics tree (T-R.4), so bring
    // each into view first.
    final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
    for (final id in [1, 2]) {
      pages.jumpToPage(id - 1);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Banner $id, $id of 4')),
        matchesSemantics(label: 'Banner $id, $id of 4'),
      );
    }
    // A broken link mustn't crash on tap either.
    await tester.tap(find.byType(ClipRRect).at(1), warnIfMissed: false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
