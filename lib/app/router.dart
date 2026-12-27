// The app's routes and guards (PLAN §1.2).

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config_provider.dart';
import '../core/config/update_required_provider.dart';
import '../core/network/dio_provider.dart' show clientInfoProvider;
import '../core/session/session_provider.dart';
import '../dev/widget_gallery_page.dart';
import '../features/account/presentation/change_password_page.dart';
import '../features/account/presentation/edit_account_page.dart';
import '../features/account/presentation/profile_page.dart';
import '../features/auth/domain/otp.dart';
import '../features/auth/presentation/forgot_password_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/otp_method_sheet.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/auth/presentation/reset_password_page.dart';
import '../features/auth/presentation/verify_otp_page.dart';
import '../features/checkout/domain/order.dart' show Order;
import '../features/checkout/presentation/checkout_controller.dart';
import '../features/checkout/presentation/checkout_page.dart';
import '../features/checkout/presentation/order_failed_page.dart';
import '../features/checkout/presentation/payment_pending_page.dart';
import '../features/checkout/presentation/payment_success_page.dart';
import '../features/device_check/presentation/device_check_page.dart';
import '../features/esims/domain/tutorial.dart';
import '../features/esims/presentation/esim_details_page.dart';
import '../features/esims/presentation/esims_page.dart';
import '../features/esims/presentation/install_steps_page.dart';
import '../features/help/presentation/help_page.dart';
import '../features/legal/presentation/legal_page.dart';
import '../features/notifications/presentation/notifications_page.dart';
import '../features/packages/presentation/destination_link_page.dart';
import '../features/packages/presentation/destination_packages_page.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/splash/presentation/update_required_page.dart';
import '../features/store/domain/destination.dart';
import '../features/store/presentation/all_destinations_controller.dart';
import '../features/store/presentation/all_destinations_page.dart';
import '../features/store/presentation/store_page.dart';
import 'app_shell.dart';
import 'deep_links.dart';
import 'not_found_page.dart';
import 'placeholder_pages.dart';

/// Route paths, and helpers that build locations.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String store = '/store';
  static const String esims = '/esims';
  static const String account = '/account';
  static const String accountEdit = '/account/edit';

  /// Edit account with the email field focused ("Add email" on Profile).
  static const String accountEditEmail = '$accountEdit?focus=email';
  static const String accountPaymentMethods = '/account/payment-methods';

  /// The notifications inbox (11.7), in the tab whose bell opened it.
  static const String storeNotifications = '/store/notifications';
  static const String accountNotifications = '/account/notifications';
  static const String deviceCheck = '/device-check';
  static const String installSteps = '/install-steps';

  /// Install steps (T-4.4) for [platform] (`?platform=ios|android`), or
  /// for this phone without it. Opened from 11.1.1b and Help (11.6).
  static String installStepsLocation({TutorialPlatform? platform}) =>
      switch (platform) {
        TutorialPlatform.ios ||
        TutorialPlatform.android => '$installSteps?platform=${platform!.wire}',
        _ => installSteps,
      };
  static const String checkout = '/checkout';
  static const String checkoutCard = '/checkout/card';
  static const String checkoutProcessing = '/checkout/processing';
  static const String updateRequired = '/update-required';
  static const String login = '/auth/login';
  static const String auth = '/auth';
  static const String authRegister = '/auth/register';
  static const String authVerify = '/auth/verify';
  static const String authForgot = '/auth/forgot';
  static const String authResetPassword = '/auth/reset-password';

  /// A legal page: `/legal/terms` (10.4) or `/legal/privacy` (10.4a).
  static String legal(String doc) => '/legal/$doc';

  static const String storeDestinations = '/store/destinations';
  static const String storeCountry = '/store/country';
  static const String storeRegion = '/store/region';

  /// The query parameter that preselects a package on a destination page
  /// (from a package banner, T-1.5).
  static const String packageIdParam = 'package_id';

  /// A destination page: `/store/country/:slug` for a country (02), and
  /// `/store/region/:slug` for a region or the global plan (03). With
  /// [packageId], `?package_id=` asks the page to preselect that package.
  static String destination(
    DestinationType type,
    String slug, {
    int? packageId,
  }) {
    final base = type == DestinationType.country ? storeCountry : storeRegion;
    final path = '$base/${Uri.encodeComponent(slug)}';
    return packageId == null ? path : '$path?$packageIdParam=$packageId';
  }

  /// A website destination link (`/{locale}/esim/{slug}`, deep_links.dart)
  /// on its way to 02 or 03: the page asks `GET /destinations/{slug}`
  /// whether it's a country or a region, then opens that page.
  static const String destinationLink = '/link/destination';

  /// [destinationLink] for [slug], with `?package_id=` to pass on.
  static String destinationLinkLocation(String slug, {int? packageId}) {
    final path = '$destinationLink/${Uri.encodeComponent(slug)}';
    return packageId == null ? path : '$path?$packageIdParam=$packageId';
  }

  /// Checkout (04) for one offer: `/checkout?package_id=&days=&slug=`.
  /// `days` is always sent; the server ignores it when the package doesn't
  /// need it (API.md §6.1). [slug] is the destination page the offer comes
  /// from: `GET /checkout/options` returns no destination, so the order
  /// summary reads its name and flag from that page.
  static String checkoutLocation({
    required int packageId,
    required int days,
    String? slug,
  }) => Uri(
    path: checkout,
    queryParameters: {
      'package_id': '$packageId',
      'days': '$days',
      if (slug != null && slug.isNotEmpty) 'slug': slug,
    },
  ).toString();

  /// Order received, CliQ pending (06): `/checkout/pending/:orderId`.
  static String checkoutPending(int orderId) => '$checkout/pending/$orderId';

  /// Payment success (06a): `/checkout/success/:orderId`.
  static String checkoutSuccess(int orderId) => '$checkout/success/$orderId';

  /// The order failed or was cancelled: `/checkout/failed/:orderId`.
  static String checkoutFailed(int orderId) => '$checkout/failed/$orderId';

  /// Order details (11.1.1a/b/c): `/esims/:id`. With [showPayment],
  /// `?pay=1` opens an awaiting-payment order with its CliQ transfer
  /// details already showing.
  static String esimDetails(int orderId, {bool showPayment = false}) =>
      showPayment ? '$esims/$orderId?$showPaymentParam=1' : '$esims/$orderId';

  /// The query parameter of [esimDetails]' `showPayment`.
  static const String showPaymentParam = 'pay';

  /// The `?tab=` value of All destinations (01.1) for each tab.
  static String destinationsTab(DestinationType type) => switch (type) {
    DestinationType.country => 'countries',
    DestinationType.region => 'regions',
    DestinationType.global => 'global',
  };

  /// All destinations (01.1) on the [tab] tab: `/store/destinations?tab=`.
  /// With [focusSearch], `&focus=search` asks the page to focus its search
  /// box (the Store's search opens it this way).
  static String allDestinations(
    DestinationType tab, {
    bool focusSearch = false,
  }) => Uri(
    path: storeDestinations,
    queryParameters: {
      'tab': destinationsTab(tab),
      if (focusSearch) 'focus': 'search',
    },
  ).toString();

  /// The widget gallery (T-0.21). Only routed in debug builds.
  static const String devGallery = '/dev/gallery';

  /// `/auth/login?from=…&reason=…`.
  ///
  /// Every auth screen (login, register, verify, forgot, reset) passes `from`
  /// on to the next, so the user ends up where they started once signed in.
  static String loginLocation({String? from, SignedOutReason? reason}) => Uri(
    path: login,
    queryParameters: {'from': ?from, 'reason': ?reason?.name},
  ).toString();

  /// Verify OTP (10.1.2): `/auth/verify?purpose=register|reset&from=…`.
  static String verifyLocation({required OtpPurpose purpose, String? from}) =>
      Uri(
        path: authVerify,
        queryParameters: {'purpose': purpose.wire, 'from': ?from},
      ).toString();

  /// The forgot-password flow: 10.2, 10.1.2 with `purpose=reset`, 10.3.
  /// A signed-in user can open it from 11.4.
  static bool isPasswordReset(Uri uri) =>
      uri.path == authForgot ||
      uri.path == authResetPassword ||
      (uri.path == authVerify && uri.queryParameters['purpose'] == 'reset');

  /// Pushed routes that need a signed-in customer (`[auth]` in PLAN §1.2).
  ///
  /// The `/esims` and `/account` tab roots aren't here: guests see an in-tab
  /// login prompt there instead. All of `/checkout` is here: checkout itself
  /// is `[auth]`, and the order pages after it read the user's orders.
  static bool needsAuth(String path) =>
      _under(path, '$esims/') ||
      _under(path, '/account/edit') ||
      _under(path, '/account/password') ||
      _under(path, accountPaymentMethods) ||
      isNotifications(path) ||
      _under(path, checkout);

  /// Whether [path] is the inbox (11.7), in either tab.
  static bool isNotifications(String path) =>
      _under(path, storeNotifications) || _under(path, accountNotifications);

  /// [from] if it's a safe in-app location to return to after sign-in or
  /// Splash: an absolute path that isn't an auth, splash or update screen.
  static String? safeFrom(String? from) {
    if (from == null || !from.startsWith('/') || from.startsWith('//')) {
      return null;
    }
    final path = Uri.tryParse(from)?.path;
    if (path == null ||
        _under(path, auth) ||
        _under(path, splash) ||
        _under(path, updateRequired)) {
      return null;
    }
    return from;
  }

  /// Whether [path] is [base] or below it (`/checkout` matches
  /// `/checkout/card/9`, not `/checkouts`).
  static bool _under(String path, String base) => base.endsWith('/')
      ? path.startsWith(base)
      : path == base || path.startsWith('$base/');
}

/// The guards, in order. Returns where to go instead of [uri], or `null` to
/// stay.
///
/// 0. Website links (App Links, Universal Links) become app locations
///    ([webLinkRedirect]); the guards below then run on that location.
/// 1. Update required: everything goes to `/update-required`.
/// 2. Session not read yet: Splash first, then back to [uri].
/// 3. `/account/orders` → `/esims`.
/// 4. Feature flags (PLAN §0.1): card routes → `/store` without
///    `card_payment`; payment-methods routes → `/account` without
///    `saved_cards`; the inbox → its tab root without
///    `notifications_inbox`.
/// 5. `[auth]` routes send guests to login, with `from`.
/// 6. Auth screens send a signed-in user on to `from` (or the Store): this is
///    how sign-in returns.
String? appRedirect({
  required Uri uri,
  required SessionState session,
  required FeatureFlags features,
  required bool updateRequired,
}) {
  final web = webLinkRedirect(uri);
  if (web != null) return web;

  final path = uri.path;
  final here = uri.toString();

  if (updateRequired) {
    return path == AppRoutes.updateRequired ? null : AppRoutes.updateRequired;
  }
  if (path == AppRoutes.updateRequired) return null;

  if (session is SessionUnknown) {
    if (path == AppRoutes.splash) return null;
    return Uri(
      path: AppRoutes.splash,
      queryParameters: {'from': here},
    ).toString();
  }

  if (AppRoutes._under(path, '/account/orders')) return AppRoutes.esims;

  if (!features.cardPayment &&
      (AppRoutes._under(path, AppRoutes.checkoutCard) ||
          AppRoutes._under(path, AppRoutes.checkoutProcessing))) {
    return AppRoutes.store;
  }
  if (!features.savedCards &&
      AppRoutes._under(path, AppRoutes.accountPaymentMethods)) {
    return AppRoutes.account;
  }
  if (!features.notificationsInbox && AppRoutes.isNotifications(path)) {
    return AppRoutes._under(path, AppRoutes.storeNotifications)
        ? AppRoutes.store
        : AppRoutes.account;
  }

  if (!session.isSignedIn && AppRoutes.needsAuth(path)) {
    return AppRoutes.loginLocation(from: here);
  }

  // Signed in, the auth screens go on to `from`, except the password reset
  // (10.2 → 10.1.2 → 10.3): it opens from "Forgot password?" on 11.4.
  if (session.isSignedIn &&
      AppRoutes._under(path, AppRoutes.auth) &&
      !AppRoutes.isPasswordReset(uri)) {
    return AppRoutes.safeFrom(uri.queryParameters['from']) ?? AppRoutes.store;
  }
  return null;
}

/// [appRedirect], for locations that come from outside the app (links).
/// Reading a path or query with broken percent-encoding (`/ar/esim/%E0%A4`,
/// `?from=%`) throws: such a link goes to the Store (still behind the
/// update-required and Splash guards) instead of failing the navigation.
String? safeAppRedirect({
  required Uri uri,
  required SessionState session,
  required FeatureFlags features,
  required bool updateRequired,
}) {
  try {
    // Decodes both now, so nothing after this can throw on them.
    uri.pathSegments;
    uri.queryParameters;
    return appRedirect(
      uri: uri,
      session: session,
      features: features,
      updateRequired: updateRequired,
    );
  } on FormatException {
    return _brokenLink(session, updateRequired);
  } on ArgumentError {
    return _brokenLink(session, updateRequired);
  }
}

String _brokenLink(SessionState session, bool updateRequired) {
  if (updateRequired) return AppRoutes.updateRequired;
  return session is SessionUnknown ? AppRoutes.splash : AppRoutes.store;
}

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Whether [a] and [b] are the same session for [appRedirect]: the same
/// kind and, when signed in, the same token.
bool _sameSession(SessionState? a, SessionState b) => switch ((a, b)) {
  (SessionSignedIn(token: final x), SessionSignedIn(token: final y)) => x == y,
  _ => a.runtimeType == b.runtimeType,
};

/// The app's [GoRouter].
///
/// It re-runs [appRedirect] when the session, the feature flags or the
/// update-required flag change. When the server ends the session (401 or
/// 403 `account_suspended`), it goes to login with the reason, from any
/// route but Splash, and returns there after sign-in.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  late final GoRouter router;

  ref.listen(sessionProvider, (previous, next) {
    final here = router.routerDelegate.currentConfiguration.uri;
    // On Splash, the session check at start-up can end the session; Splash
    // routes itself once everything has loaded (update-required first).
    if (previous is SessionSignedIn &&
        next is SessionGuest &&
        next.reason != null &&
        here.path != AppRoutes.splash) {
      router.go(
        AppRoutes.loginLocation(
          from: AppRoutes.safeFrom(here.toString()),
          reason: next.reason,
        ),
      );
    } else if (!_sameSession(previous, next)) {
      // A pushed auth screen (Login from the Store header, Register from a
      // pushed Login) sits on top of the base location, and a refresh only
      // re-runs the redirect on the base: leave it explicitly, for its
      // `from`, like the redirect does for an auth base location.
      final leave = previous is! SessionSignedIn && next is SessionSignedIn
          ? _afterSignIn(router)
          : null;
      if (leave != null) {
        router.go(leave);
      } else {
        // Redirects read only the kind of session. A new user object for
        // the same token (`updateUser` after an edit) mustn't refresh: that
        // would bring back a page that was just popped.
        refresh.value++;
      }
    }
  });
  ref.listen(
    remoteAppConfigProvider.select((c) => c.features),
    (_, _) => refresh.value++,
  );
  ref.listen(updateRequiredProvider, (_, _) => refresh.value++);
  // A config that arrives after Splash (a slow start, a background retry)
  // can still say this version is too old.
  ref.listen(remoteAppConfigProvider, (_, config) {
    final client = ref.read(clientInfoProvider);
    if (config.isUpdateRequired(client.appVersion, client.platform)) {
      ref.read(updateRequiredProvider.notifier).require();
    }
  });

  router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => safeAppRedirect(
      uri: state.uri,
      session: ref.read(sessionProvider),
      features: ref.read(remoteAppConfigProvider).features,
      updateRequired: ref.read(updateRequiredProvider),
    ),
    // An unknown location, or one go_router can't read: the Store.
    errorBuilder: (context, state) => const NotFoundPage(),
    routes: appRoutes(),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// Where to go once a guest has signed in, when the route on top is an auth
/// screen pushed over another page: its `from`, or the Store. `null` when
/// the top isn't a pushed auth screen (the redirect handles an auth base
/// location) or it's the password reset.
String? _afterSignIn(GoRouter router) {
  final config = router.routerDelegate.currentConfiguration;
  if (config.isEmpty) return null;
  final last = config.last;
  if (last is! ImperativeRouteMatch) return null;
  final top = last.matches.uri;
  if (!AppRoutes._under(top.path, AppRoutes.auth) ||
      AppRoutes.isPasswordReset(top)) {
    return null;
  }
  return AppRoutes.safeFrom(top.queryParameters['from']) ?? AppRoutes.store;
}

/// Sends an order route with an id that isn't a number to the Store.
String? _orderIdRedirect(BuildContext context, GoRouterState state) =>
    int.tryParse(state.pathParameters['orderId'] ?? '') == null
    ? AppRoutes.store
    : null;

/// The phone (E.164) one auth screen fills in on the next. It's passed as
/// `extra`, not in the location, which ends up in `from` and in logs.
String? _phoneExtra(GoRouterState state) =>
    state.extra is String ? state.extra! as String : null;

GoRoute _page(
  String path,
  String screen, {
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  routes: routes,
  builder: (context, state) => PlaceholderPage(screen: screen, uri: state.uri),
);

/// Every route. [includeDev] adds the debug-only `/dev/gallery`; it's
/// [kDebugMode], so release and profile builds don't have the route (and the
/// gallery code is tree-shaken out).
List<RouteBase> appRoutes({bool includeDev = kDebugMode}) => [
  GoRoute(
    path: AppRoutes.splash,
    builder: (context, state) =>
        SplashScreen(from: state.uri.queryParameters['from']),
  ),
  StatefulShellRoute.indexedStack(
    builder: (context, state, shell) => AppShell(navigationShell: shell),
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.store,
            builder: (context, state) => const StorePage(),
            routes: [
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const NotificationsPage(),
              ),
              GoRoute(
                path: 'destinations',
                builder: (context, state) => AllDestinationsPage(
                  args: AllDestinationsArgs.fromQuery(
                    state.uri.queryParameters,
                  ),
                ),
              ),
              GoRoute(
                path: 'country/:slug',
                builder: (context, state) => DestinationPackagesPage(
                  slug: state.pathParameters['slug']!,
                  packageId: int.tryParse(
                    state.uri.queryParameters[AppRoutes.packageIdParam] ?? '',
                  ),
                ),
              ),
              GoRoute(
                path: 'region/:slug',
                builder: (context, state) => DestinationPackagesPage(
                  slug: state.pathParameters['slug']!,
                  packageId: int.tryParse(
                    state.uri.queryParameters[AppRoutes.packageIdParam] ?? '',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.esims,
            builder: (context, state) => const EsimsPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => EsimDetailsPage(
                  // A path that isn't a number reads as an unknown order.
                  orderId: int.tryParse(state.pathParameters['id']!) ?? 0,
                  showPayment:
                      state.uri.queryParameters[AppRoutes.showPaymentParam] ==
                      '1',
                ),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.account,
            builder: (context, state) => const ProfilePage(),
            routes: [
              // Redirected to /esims by appRedirect.
              _page('orders', '11.1'),
              GoRoute(
                path: 'edit',
                builder: (context, state) => EditAccountPage(
                  focusEmail: state.uri.queryParameters['focus'] == 'email',
                ),
              ),
              GoRoute(
                path: 'password',
                builder: (context, state) => const ChangePasswordPage(),
              ),
              _page('payment-methods', '11.5'),
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const NotificationsPage(),
              ),
              GoRoute(
                path: 'help',
                builder: (context, state) => const HelpPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  ),
  GoRoute(
    path: '${AppRoutes.destinationLink}/:slug',
    builder: (context, state) => DestinationLinkPage(
      slug: state.pathParameters['slug']!,
      packageId: int.tryParse(
        state.uri.queryParameters[AppRoutes.packageIdParam] ?? '',
      ),
    ),
  ),
  GoRoute(
    path: AppRoutes.deviceCheck,
    builder: (context, state) => const DeviceCheckPage(),
  ),
  GoRoute(
    path: AppRoutes.installSteps,
    builder: (context, state) => InstallStepsPage(
      platform: TutorialPlatform.tryPhone(
        state.uri.queryParameters['platform'],
      ),
    ),
  ),
  // Checkout (04). Its follow-up pages are routes of their own, not
  // children: a child would also build checkout under it, which needs a
  // `package_id`.
  GoRoute(
    path: AppRoutes.checkout,
    redirect: (context, state) =>
        CheckoutRequest.fromUri(state.uri) == null ? AppRoutes.store : null,
    builder: (context, state) =>
        CheckoutPage(request: CheckoutRequest.fromUri(state.uri)!),
  ),
  _page('${AppRoutes.checkout}/card/:orderId', '04c'),
  _page('${AppRoutes.checkout}/processing/:orderId', '04d'),
  GoRoute(
    path: '${AppRoutes.checkout}/pending/:orderId',
    redirect: _orderIdRedirect,
    builder: (context, state) => PaymentPendingPage(
      orderId: int.parse(state.pathParameters['orderId']!),
    ),
  ),
  GoRoute(
    path: '${AppRoutes.checkout}/success/:orderId',
    redirect: _orderIdRedirect,
    builder: (context, state) => PaymentSuccessPage(
      orderId: int.parse(state.pathParameters['orderId']!),
      initialOrder: state.extra is Order ? state.extra! as Order : null,
    ),
  ),
  GoRoute(
    path: '${AppRoutes.checkout}/failed/:orderId',
    redirect: _orderIdRedirect,
    builder: (context, state) => OrderFailedPage(
      orderId: int.parse(state.pathParameters['orderId']!),
      initialOrder: state.extra is Order ? state.extra! as Order : null,
    ),
  ),
  GoRoute(
    path: AppRoutes.updateRequired,
    builder: (context, state) => const UpdateRequiredPage(),
  ),
  GoRoute(
    path: AppRoutes.login,
    builder: (context, state) =>
        LoginPage.fromUri(state.uri, phone: _phoneExtra(state)),
  ),
  GoRoute(
    path: AppRoutes.authRegister,
    builder: (context, state) => RegisterPage.fromUri(
      state.uri,
      phone: _phoneExtra(state),
      onChecked: (context, draft) => openSignUpOtpSheet(
        context,
        draft,
        from: AppRoutes.safeFrom(state.uri.queryParameters['from']),
      ),
    ),
  ),
  GoRoute(
    path: AppRoutes.authVerify,
    redirect: (context, state) =>
        OtpPurpose.tryParse(state.uri.queryParameters['purpose']) == null
        ? AppRoutes.login
        : null,
    builder: (context, state) => VerifyOtpPage.fromUri(state.uri),
  ),
  GoRoute(
    path: AppRoutes.authForgot,
    builder: (context, state) => ForgotPasswordPage.fromUri(state.uri),
  ),
  GoRoute(
    path: AppRoutes.authResetPassword,
    builder: (context, state) => ResetPasswordPage.fromUri(state.uri),
  ),
  GoRoute(
    path: '/legal/:doc',
    redirect: (context, state) =>
        LegalDoc.tryParse(state.pathParameters['doc']) == null
        ? AppRoutes.store
        : null,
    // A full-screen dialog (PLAN 10.4): it slides up and closes with ×.
    pageBuilder: (context, state) => MaterialPage<void>(
      key: state.pageKey,
      fullscreenDialog: true,
      child: LegalPage(doc: LegalDoc.tryParse(state.pathParameters['doc'])!),
    ),
  ),
  if (includeDev)
    GoRoute(
      path: AppRoutes.devGallery,
      builder: (context, state) => const WidgetGalleryPage(),
    ),
];
