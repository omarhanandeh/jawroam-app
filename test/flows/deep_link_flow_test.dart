// Website links opened in the app (App Links / Universal Links,
// app/deep_links.dart): the platform hands the link's path to the router,
// which maps it to a screen. The whole app runs on the real Dio
// repositories against the fixture server.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/packages/presentation/destination_link_page.dart';
import 'package:jawroam_app/features/packages/presentation/destination_packages_page.dart';
import 'package:jawroam_app/features/store/presentation/store_page.dart';
import 'package:jawroam_app/core/widgets/app_top_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'fixture_server.dart';
import 'flow_helpers.dart';

void main() {
  late FixtureServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FixtureServer({
      'GET /auth/me': 'auth_me.json',
      'GET /home': 'home.json',
      'GET /devices/check': 'devices_check_unknown.json',
      'GET /destinations/turkey': 'destination_country.json',
      // Another slug of the same country (an alias, or slug_ar): the app
      // opens the server's slug.
      'GET /destinations/turkiye': 'destination_country.json',
      'GET /destinations/%D8%AA%D8%B1%D9%83%D9%8A%D8%A7':
          'destination_country.json',
      'GET /destinations/europe': 'destination_region.json',
      'GET /destinations/atlantis': 'errors/destination_not_found',
      'GET /destinations/offline': offline,
      'GET /esims': 'esims_list.json',
      'GET /esims/1203': 'esim_ready.json',
      'GET /tutorials': 'tutorials_install_android.json',
    });
  });

  Future<TestApp> start(WidgetTester tester, {bool signedIn = false}) async {
    usePhoneScreen(tester);
    final user = signedIn ? await fixtureUser(tester) : null;
    final app = await pumpTestApp(
      tester,
      store: user == null ? null : signedInStore(user),
      settle: false,
      overrides: [
        ...server.overrides,
        pushServiceProvider.overrideWithValue(MockPushService()),
      ],
    );
    await settle(tester);
    return app;
  }

  testWidgets('a country link opens 02 with its package, in the app\'s '
      'language', (tester) async {
    final app = await start(tester);
    final language = app.container.read(localeProvider);

    await goTo(app, '/en/esim/turkey?package=303');

    expect(app.location, '/store/country/turkey?package_id=303');
    expect(find.byType(DestinationPackagesPage), findsOneWidget);
    expect(find.byType(DestinationLinkPage), findsNothing);
    // Back goes to the Store.
    expect(app.router.canPop(), isTrue);
    expect(app.container.read(localeProvider), language);
    await leave(app);
  });

  testWidgets('a full URL works the same', (tester) async {
    final app = await start(tester);
    await goTo(app, 'https://www.jawroam.com/ar/countries/europe');
    expect(app.location, '/store/region/europe');
    await leave(app);
  });

  testWidgets('a region slug opens 03', (tester) async {
    final app = await start(tester);
    await goTo(app, '/ar/esim/europe');
    expect(app.location, '/store/region/europe');
    expect(find.byType(DestinationPackagesPage), findsOneWidget);
    await leave(app);
  });

  testWidgets('another slug of a destination opens the server\'s slug', (
    tester,
  ) async {
    final app = await start(tester);
    await goTo(app, '/en/esim/turkiye');
    expect(app.location, '/store/country/turkey');
    await goTo(app, '/ar/esim/%D8%AA%D8%B1%D9%83%D9%8A%D8%A7');
    expect(app.location, '/store/country/turkey');
    await leave(app);
  });

  testWidgets('an unknown destination goes to the Store', (tester) async {
    final app = await start(tester);
    await goTo(app, '/en/esim/atlantis');
    expect(app.location, '/store');
    expect(find.byType(StorePage), findsOneWidget);
  });

  testWidgets('offline, the resolver shows the error with retry', (
    tester,
  ) async {
    final app = await start(tester);
    await goTo(app, '/en/esim/offline');
    expect(app.location, '/link/destination/offline');
    expect(find.byType(ErrorView), findsOneWidget);
    await leave(app);
  });

  testWidgets('a failed link isn’t a dead end: back and "back to the store" '
      'open the Store', (tester) async {
    final app = await start(tester);
    await goTo(app, '/en/esim/offline');
    expect(find.byType(ErrorView), findsOneWidget);
    // Nothing is under the page, yet the bar has its back button.
    expect(app.router.canPop(), isFalse);
    await tapAndSettle(tester, find.byType(AppBackButton));
    expect(app.location, '/store');
    expect(find.byType(StorePage), findsOneWidget);

    await goTo(app, '/en/esim/offline');
    await tapAndSettle(tester, find.text('ارجع للمتجر'));
    expect(app.location, '/store');
  });

  testWidgets('a link with broken percent-encoding opens the Store', (
    tester,
  ) async {
    final app = await start(tester);
    for (final link in [
      '/ar/esim/%E0%A4',
      'https://jawroam.com/ar/esim/%E0%A4',
      '/store/country/%E0%A4',
    ]) {
      await goTo(app, link);
      expect(tester.takeException(), isNull, reason: link);
      expect(app.location, '/store', reason: link);
      expect(find.byType(StorePage), findsOneWidget, reason: link);
    }
  });

  testWidgets('a location with no route shows no go_router page: the Store', (
    tester,
  ) async {
    final app = await start(tester);
    for (final link in ['/', '/devices', '/nope/at/all']) {
      await goTo(app, link);
      expect(tester.takeException(), isNull, reason: link);
      expect(find.text('Page Not Found'), findsNothing, reason: link);
      expect(app.location, '/store', reason: link);
    }
  });

  testWidgets('a website page without a screen goes to the Store', (
    tester,
  ) async {
    final app = await start(tester);
    await goTo(app, '/ar/how-it-works');
    expect(app.location, '/store');
  });

  testWidgets('a guest signs in before an order opens', (tester) async {
    final app = await start(tester);
    await goTo(app, '/en/account/orders/1203');
    expect(find.byType(LoginPage), findsOneWidget);
    expect(Uri.parse(app.location).queryParameters['from'], '/esims/1203');
  });

  testWidgets('signed in, an order link opens its details', (tester) async {
    final app = await start(tester, signedIn: true);
    await goTo(app, '/ar/account/orders/1203');
    expect(app.location, '/esims/1203');
    expect(find.byType(EsimDetailsPage), findsOneWidget);
    await leave(app);
  });

  testWidgets('a link that starts the app goes through Splash', (tester) async {
    usePhoneScreen(tester);
    final app = await pumpTestApp(
      tester,
      settle: false,
      overrides: [
        ...server.overrides,
        pushServiceProvider.overrideWithValue(MockPushService()),
      ],
    );
    // Before the session is read: the link waits behind Splash.
    app.router.go('/en/esim/turkey');
    await settle(tester, time: const Duration(seconds: 2));
    expect(app.location, '/store/country/turkey');
    await leave(app);
  });

  testWidgets('pushed from a banner, the resolver is replaced in place', (
    tester,
  ) async {
    final app = await start(tester);
    expect(app.location, '/store');
    app.router.push('/link/destination/europe?package_id=7');
    await settle(tester);
    expect(top(app), '/store/region/europe?package_id=7');
    expect(find.byType(DestinationLinkPage), findsNothing);
    // Back returns to the Store, not to the resolver.
    app.router.pop();
    await settle(tester);
    expect(top(app), '/store');
  });
}
