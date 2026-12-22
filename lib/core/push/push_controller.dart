// Push notifications at app level (TASKS T-6.4, T-6.6, T-6.7): starts the
// registrar, sets up the Android channels, shows and handles foreground
// pushes, re-reads the permission on resume, and opens the order of a
// tapped push. A push that arrives or is tapped also refreshes the inbox's
// unread count (the count itself is read again on resume too).
//
// Taps are generic (decided 2026-12-21): any push with an `order_id` opens
// Order details for it, whatever its event, known to this version or not.
// Without an `order_id` the tap just opens the app. Taps are handled
// whatever `features.push_notifications` says: a push only arrives if the
// server sent one, and a cold-start tap while `/app-config` is unreachable
// must still open the order.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../features/esims/presentation/esim_details_controller.dart';
import '../../features/esims/presentation/esims_controller.dart';
import '../../features/notifications/presentation/inbox_controller.dart';
import '../../features/notifications/presentation/unread_count.dart';
import '../../l10n/app_localizations.dart';
import '../config/app_config_provider.dart';
import '../locale/locale_provider.dart';
import '../session/session_provider.dart';
import 'push_message.dart';
import 'push_permission.dart';
import 'push_registrar.dart';
import 'push_service.dart';
import 'push_service_provider.dart';

/// The Android channel names in [locale].
PushChannelNames pushChannelNames(Locale locale) {
  final t = lookupAppLocalizations(locale);
  return PushChannelNames(
    orders: t.pushChannelOrders,
    ordersDescription: t.pushChannelOrdersDescription,
    usage: t.pushChannelUsage,
    usageDescription: t.pushChannelUsageDescription,
  );
}

class PushController {
  PushController(this._ref);

  final Ref _ref;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  AppLifecycleListener? _lifecycle;

  /// The order of a tap that waits for Splash.
  int? _pending;
  GoRouterDelegateListener? _routerListener;

  PushService get _service => _ref.read(pushServiceProvider);

  bool get _enabled =>
      _ref.read(remoteAppConfigProvider).features.pushNotifications;

  void _start() {
    _ref.read(pushRegistrarProvider);
    _ref.listen(
      remoteAppConfigProvider.select((c) => c.features.pushNotifications),
      (_, enabled) {
        if (enabled) _setUp();
      },
      fireImmediately: true,
    );
    _ref.listen(localeProvider, (_, _) {
      if (_enabled) _setUp();
    });
    _subscriptions
      ..add(_service.foreground.listen(_onForeground))
      ..add(_service.taps.listen(open));
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    unawaited(_initialTap());
  }

  void _dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _lifecycle?.dispose();
    _stopWaiting();
  }

  Future<void> _setUp() async {
    await _service.setUp(pushChannelNames(_ref.read(localeProvider)));
    await _ref.read(pushPermissionProvider.notifier).refresh();
  }

  void _onResume() {
    // The user may have turned notifications on or off in the settings.
    if (_enabled) _ref.read(pushPermissionProvider.notifier).refresh();
  }

  Future<void> _initialTap() async {
    final message = await _service.initialTap();
    if (message != null) open(message);
  }

  void _onForeground(PushMessage message) {
    _service.showForeground(
      message,
      pushChannelNames(_ref.read(localeProvider)),
    );
    _refresh(message.orderId);
  }

  /// Reloads what shows [orderId]: the orders list, and its details page
  /// if open. Every push is also an inbox entry (API.md §5.7): the unread
  /// count is read again and an open inbox reloads.
  void _refresh(int? orderId) {
    if (_ref.read(sessionProvider) is! SessionSignedIn) return;
    _ref.invalidate(esimsControllerProvider);
    if (orderId != null) _ref.invalidate(esimDetailsProvider(orderId));
    unawaited(_ref.read(unreadNotificationsProvider.notifier).refresh());
    _ref.invalidate(inboxControllerProvider);
  }

  /// Opens the order of a tapped push: at once, or once Splash is done.
  void open(PushMessage message) {
    final orderId = message.orderId;
    if (orderId == null) return;
    _pending = orderId;
    _deliver();
  }

  void _deliver() {
    final orderId = _pending;
    if (orderId == null) return;
    final router = _ref.read(routerProvider);
    final path = router.routerDelegate.currentConfiguration.uri.path;
    final waiting =
        _ref.read(sessionProvider) is SessionUnknown ||
        path.isEmpty ||
        path == AppRoutes.splash;
    if (waiting) {
      _waitForRouter(router);
      return;
    }
    _stopWaiting();
    _pending = null;
    _refresh(orderId);
    // A guest is sent to login with `from` by the router, and comes back
    // here after signing in; update-required still wins.
    router.go(AppRoutes.esimDetails(orderId));
  }

  void _waitForRouter(GoRouter router) {
    if (_routerListener != null) return;
    final delegate = router.routerDelegate;
    void listener() => _deliver();
    delegate.addListener(listener);
    _routerListener = GoRouterDelegateListener(delegate, listener);
  }

  void _stopWaiting() {
    _routerListener?.remove();
    _routerListener = null;
  }
}

/// A listener on a router delegate, to remove later.
class GoRouterDelegateListener {
  GoRouterDelegateListener(this.delegate, this.listener);

  final Listenable delegate;
  final VoidCallback listener;

  void remove() => delegate.removeListener(listener);
}

/// Started by the app root (`JawroamApp`).
final pushControllerProvider = Provider<PushController>((ref) {
  final controller = PushController(ref).._start();
  ref.onDispose(controller._dispose);
  return controller;
});
