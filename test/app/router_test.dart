import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/features/account/presentation/change_password_page.dart';
import 'package:jawroam_app/features/account/presentation/edit_account_page.dart';
import 'package:jawroam_app/features/help/presentation/help_page.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/app/placeholder_pages.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/auth/presentation/forgot_password_page.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/checkout/presentation/order_failed_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_success_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/esims/presentation/esims_page.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';
import 'package:jawroam_app/features/legal/presentation/legal_page.dart';
import 'package:jawroam_app/features/packages/presentation/destination_packages_page.dart';
import 'package:jawroam_app/features/store/presentation/all_destinations_page.dart';
import 'package:jawroam_app/features/store/presentation/store_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_orders_repository.dart';
import '../helpers/memory_session_store.dart';
import '../helpers/test_app.dart';

const _flagsOn = RemoteAppConfig(
  features: FeatureFlags(cardPayment: true, savedCards: true),
  links: AppLinks(devicesUrl: 'https://jawroam.com/ar/devices'),
);

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// A store that already holds a signed-in session.
  MemorySessionStore signedInStore() => MemorySessionStore()
    ..saved = null
    ..write(StoredSession(token: '7|abc', user: user));

  /// The screen on top: a placeholder's number, or the number of a built
  /// screen.
  String? screen(WidgetTester tester) {
    final pages = tester.widgetList<PlaceholderPage>(
      find.byType(PlaceholderPage),
    );
    if (pages.isNotEmpty) return pages.last.screen;
    if (find.byType(EsimDetailsPage).evaluate().isNotEmpty) return '11.1.1';
    if (find.byType(EsimsPage).evaluate().isNotEmpty) return '11.1';
    if (find.byType(EditAccountPage).evaluate().isNotEmpty) return '11.2';
    if (find.byType(HelpPage).evaluate().isNotEmpty) return '11.6';
    if (find.byType(ChangePasswordPage).evaluate().isNotEmpty) return '11.4';
    if (find.byType(ProfilePage).evaluate().isNotEmpty) return '11';
    if (find.byType(AllDestinationsPage).evaluate().isNotEmpty) return '01.1';
    if (find.byType(DeviceCheckPage).evaluate().isNotEmpty) return '09';
    if (find.byType(InstallStepsPage).evaluate().isNotEmpty) {
      return 'install-steps';
    }
    if (find.byType(RegisterPage).evaluate().isNotEmpty) return '10.1';
    if (find.byType(ForgotPasswordPage).evaluate().isNotEmpty) return '10.2';
    if (find.byType(LegalPage).evaluate().isNotEmpty) return '10.4';
    if (find.byType(LoginPage).evaluate().isNotEmpty) return '10';
    if (find.byType(CheckoutPage).evaluate().isNotEmpty) return '04';
    if (find.byType(PaymentPendingPage).evaluate().isNotEmpty) return '06';
    if (find.byType(PaymentSuccessPage).evaluate().isNotEmpty) return '06a';
    if (find.byType(OrderFailedPage).evaluate().isNotEmpty) return '06-failed';
    final packages = tester.widgetList<DestinationPackagesPage>(
      find.byType(DestinationPackagesPage),
    );
    if (packages.isNotEmpty) {
      // Both pages are the same widget; the route tells them apart.
      return GoRouterState.of(tester.element(find.byWidget(packages.last)))
              .uri
              .path
              .startsWith('/store/region/')
          ? '03'
          : '02';
    }
    return find.byType(StorePage).evaluate().isEmpty ? null : '01';
  }

  group('appRedirect', () {
    String? redirect(
      String location, {
      SessionState session = const SessionGuest(),
      FeatureFlags features = const FeatureFlags(),
      bool updateRequired = false,
      bool deviceCheckAvailable = true,
    }) => appRedirect(
      uri: Uri.parse(location),
      session: session,
      features: features,
      updateRequired: updateRequired,
      deviceCheckAvailable: deviceCheckAvailable,
    );

    final signedIn = SessionSignedIn(
      token: '1|x',
      user: User.fromJson({
        'id': 1,
        'name': 'A',
        'phone': '962790000001',
        'email': null,
        'phone_verified': true,
        'locale': 'ar',
        'created_at': '2026-01-01T00:00:00+03:00',
      }),
    );

    test('update required sends everything to /update-required', () {
      expect(redirect('/store', updateRequired: true), '/update-required');
      expect(redirect('/auth/login', updateRequired: true), '/update-required');
      expect(redirect('/update-required', updateRequired: true), isNull);
    });

    test('an unknown session goes through Splash first', () {
      expect(
        redirect('/esims/5', session: const SessionUnknown()),
        '/splash?from=%2Fesims%2F5',
      );
      expect(redirect('/splash', session: const SessionUnknown()), isNull);
    });

    test('guests: [auth] routes go to login with from', () {
      for (final location in [
        '/esims/5',
        '/account/edit',
        '/account/password',
        '/checkout?package_id=3&days=7',
        '/checkout/pending/9',
      ]) {
        expect(
          redirect(location),
          AppRoutes.loginLocation(from: location),
          reason: location,
        );
      }
    });

    test('guests: tab roots and public routes stay', () {
      for (final location in [
        '/store',
        '/store/country/turkey',
        '/esims',
        '/account',
        '/account/help',
        '/device-check',
        '/install-steps',
        '/legal/terms',
        '/auth/login',
      ]) {
        expect(redirect(location), isNull, reason: location);
      }
    });

    test('flags off: card → /store, payment methods → /account', () {
      final session = signedIn;
      expect(redirect('/checkout/card/9', session: session), '/store');
      expect(redirect('/checkout/processing/9', session: session), '/store');
      expect(
        redirect('/account/payment-methods', session: session),
        '/account',
      );
      expect(
        redirect('/account/payment-methods/add', session: session),
        '/account',
      );
    });

    test('without links.devices_url, /device-check → /store', () {
      expect(redirect('/device-check', deviceCheckAvailable: false), '/store');
      expect(
        redirect(
          '/device-check',
          session: signedIn,
          deviceCheckAvailable: false,
        ),
        '/store',
      );
      expect(redirect('/device-check'), isNull);
    });

    test('flags on: card and payment-methods routes open', () {
      const on = FeatureFlags(cardPayment: true, savedCards: true);
      expect(
        redirect('/checkout/card/9', session: signedIn, features: on),
        isNull,
      );
      expect(
        redirect('/account/payment-methods', session: signedIn, features: on),
        isNull,
      );
    });

    test('a flag redirect comes before the login redirect', () {
      expect(redirect('/checkout/card/9'), '/store');
      expect(redirect('/account/payment-methods'), '/account');
    });

    test('/account/orders → /esims', () {
      expect(redirect('/account/orders', session: signedIn), '/esims');
    });

    test('signed in: auth screens go on to from, or the Store', () {
      expect(
        redirect(
          '/auth/login?from=%2Fcheckout%3Fpackage_id%3D3',
          session: signedIn,
        ),
        '/checkout?package_id=3',
      );
      expect(
        redirect('/auth/verify?from=%2Fesims', session: signedIn),
        '/esims',
      );
      expect(redirect('/auth/login', session: signedIn), '/store');
      expect(
        redirect('/auth/verify?purpose=register', session: signedIn),
        '/store',
      );
    });

    test('signed in: the password reset stays open (from 11.4)', () {
      for (final path in [
        '/auth/forgot?from=%2Faccount',
        '/auth/verify?purpose=reset&from=%2Faccount',
        '/auth/reset-password?from=%2Faccount',
      ]) {
        expect(redirect(path, session: signedIn), isNull, reason: path);
      }
    });

    test(
      'safeFrom rejects other sites and auth, splash and update screens',
      () {
        expect(AppRoutes.safeFrom('/esims/5?x=1'), '/esims/5?x=1');
        for (final from in [
          null,
          '',
          'https://evil.test',
          '//evil.test/x',
          'store',
          '/auth/login',
          '/splash',
          '/update-required',
        ]) {
          expect(AppRoutes.safeFrom(from), isNull, reason: from);
        }
      },
    );
  });

  group('routes', () {
    testWidgets('every MVP route opens its page or placeholder', (
      tester,
    ) async {
      final app = await pumpTestApp(
        tester,
        store: signedInStore(),
        config: _flagsOn,
        overrides: [
          ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
        ],
      );
      const routes = {
        '/store': '01',
        '/store/destinations?tab=countries': '01.1',
        '/store/country/turkey': '02',
        '/store/region/europe': '03',
        '/esims': '11.1',
        '/esims/5': '11.1.1',
        '/account': '11',
        '/account/edit': '11.2',
        '/account/password': '11.4',
        '/account/payment-methods': '11.5',
        '/account/help': '11.6',
        '/device-check': '09',
        '/install-steps': 'install-steps',
        '/install-steps?platform=ios': 'install-steps',
        '/checkout?package_id=3&days=7': '04',
        '/checkout/card/9': '04c',
        '/checkout/processing/9': '04d',
        '/checkout/pending/9': '06',
        '/checkout/success/9': '06a',
        '/checkout/failed/9': '06-failed',
        '/legal/terms': '10.4',
        '/legal/privacy': '10.4',
      };
      for (final MapEntry(key: location, value: id) in routes.entries) {
        await app.go(location);
        expect(app.location, location);
        expect(screen(tester), id, reason: location);
      }
    });

    testWidgets('auth routes open their pages for guests', (tester) async {
      final app = await pumpTestApp(tester);
      const routes = {
        '/auth/login': '10',
        '/auth/register': '10.1',
        '/auth/forgot': '10.2',
      };
      for (final MapEntry(key: location, value: id) in routes.entries) {
        await app.go(location);
        expect(app.location, location);
        expect(screen(tester), id, reason: location);
      }
      // 10.1.2 is a real page (T-2.9): with no code in memory it goes back
      // to the start of its flow.
      await app.go('/auth/verify?purpose=register');
      expect(app.location, '/auth/register');
      await app.go('/auth/verify?purpose=reset');
      expect(app.location, '/auth/forgot');
      // So is 10.3 (T-2.11), without a reset token.
      await app.go('/auth/reset-password');
      expect(app.location, '/auth/forgot');
    });

    testWidgets('checkout without a package goes to the Store', (tester) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      for (final location in ['/checkout', '/checkout?package_id=x']) {
        await app.go(location);
        expect(app.location, '/store', reason: location);
      }
    });

    testWidgets('an unknown legal document goes to the Store', (tester) async {
      final app = await pumpTestApp(tester);
      await app.go('/legal/cookies');
      expect(app.location, '/store');
    });
  });

  group('auth guard', () {
    testWidgets('tab roots open for guests without a redirect', (tester) async {
      final app = await pumpTestApp(tester);
      await app.go('/esims');
      expect(app.location, '/esims');
      await app.go('/account');
      expect(app.location, '/account');
    });

    testWidgets('a guest is sent to login and returns to from after sign-in', (
      tester,
    ) async {
      final app = await pumpTestApp(tester);
      await app.go('/checkout?package_id=3&days=7');
      expect(
        app.location,
        AppRoutes.loginLocation(from: '/checkout?package_id=3&days=7'),
      );
      expect(screen(tester), '10');

      await app.container
          .read(sessionProvider.notifier)
          .signIn(token: '7|abc', user: user);
      await tester.pumpAndSettle();
      expect(app.location, '/checkout?package_id=3&days=7');
      expect(screen(tester), '04');
    });

    testWidgets('a restored session opens [auth] routes', (tester) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      await app.go('/esims/5');
      expect(app.location, '/esims/5');
    });
  });

  group('feature flags', () {
    testWidgets('card and payment-methods routes redirect while off', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      await app.go('/checkout/card/9');
      expect(app.location, '/store');
      await app.go('/checkout/processing/9');
      expect(app.location, '/store');
      await app.go('/account/payment-methods');
      expect(app.location, '/account');
    });

    testWidgets('/account/orders goes to /esims', (tester) async {
      final app = await pumpTestApp(
        tester,
        store: signedInStore(),
        overrides: [
          ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
        ],
      );
      await app.go('/account/orders');
      expect(app.location, '/esims');
    });
  });

  group('session end and update', () {
    testWidgets('401 → login with "session expired", then back', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      await app.go('/esims/5');

      app.container.read(onSignedOutProvider)(
        SignedOutReason.sessionExpired,
        'Unauthenticated.',
      );
      await tester.pumpAndSettle();

      expect(
        app.location,
        AppRoutes.loginLocation(
          from: '/esims/5',
          reason: SignedOutReason.sessionExpired,
        ),
      );
      expect(find.text('انتهت جلستك. سجّل دخولك مرة ثانية.'), findsOneWidget);

      await app.container
          .read(sessionProvider.notifier)
          .signIn(token: '8|new', user: user);
      await tester.pumpAndSettle();
      expect(app.location, '/esims/5');
    });

    testWidgets('403 account_suspended → login with the server message', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      await app.go('/store/country/turkey');

      app.container.read(onSignedOutProvider)(
        SignedOutReason.suspended,
        'تم إيقاف حسابك.',
      );
      await tester.pumpAndSettle();

      expect(
        app.location,
        AppRoutes.loginLocation(
          from: '/store/country/turkey',
          reason: SignedOutReason.suspended,
        ),
      );
      expect(find.text('تم إيقاف حسابك.'), findsOneWidget);
    });

    testWidgets('a normal sign-out on an [auth] route goes to login', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, store: signedInStore());
      await app.go('/account/edit');
      await app.container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(app.location, AppRoutes.loginLocation(from: '/account/edit'));
      expect(find.textContaining('انتهت'), findsNothing);
    });

    testWidgets('426 → /update-required, from any route', (tester) async {
      final app = await pumpTestApp(tester);
      await app.go('/store/country/turkey');

      app.container.read(onUpdateRequiredProvider)();
      await tester.pumpAndSettle();
      expect(app.location, '/update-required');

      await app.go('/store');
      expect(app.location, '/update-required');
    });
  });

  group('tabs', () {
    testWidgets('each tab keeps its own stack', (tester) async {
      final app = await pumpTestApp(
        tester,
        store: signedInStore(),
        overrides: [
          ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
        ],
      );
      await app.go('/store/country/turkey');
      await app.go('/esims/5');

      await tester.tap(find.text('المتجر'));
      await tester.pumpAndSettle();
      expect(app.location, '/store/country/turkey');

      await tester.tap(find.text('شرائحي'));
      await tester.pumpAndSettle();
      expect(app.location, '/esims/5');

      // Tapping the current tab again returns to its root.
      await tester.tap(find.text('شرائحي'));
      await tester.pumpAndSettle();
      expect(app.location, '/esims');

      await tester.tap(find.text('حسابي'));
      await tester.pumpAndSettle();
      expect(app.location, '/account');
    });
  });
}
