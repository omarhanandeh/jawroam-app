// Phase 6 in the running app, with the mock push service: the explanation
// sheet on 06 (T-6.5), the حسابي Notifications row and the order banner
// (2026-12-22, replacing the T-6.8 hint), the channels (T-6.4), and the
// tapped push opening its order (T-6.7, generic on any order_id).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/push/push_message.dart';
import 'package:jawroam_app/core/push/push_permission.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/notifications/data/push_tokens_repository.dart';
import 'package:jawroam_app/features/notifications/presentation/push_permission_sheet.dart';
import 'package:jawroam_app/features/notifications/presentation/push_settings_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/golden.dart';
import '../../helpers/memory_session_store.dart';
import '../../helpers/test_app.dart';

const _pushOn = RemoteAppConfig(
  features: FeatureFlags(pushNotifications: true),
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

const _pushOff = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

void main() {
  late User user;
  late MockPushService service;
  TestApp? opened;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() {
    service = MockPushService();
    opened = null;
  });

  /// [testWidgets] that leaves polling pages at the end, so their timers
  /// are cancelled before the test checks for pending timers.
  void flow(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      final app = opened;
      if (app != null) {
        // `/esims` first: the tab keeps its stack, so an Order details page
        // left under it would keep polling.
        app.router.go('/esims');
        await tester.pump();
        app.router.go('/store');
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  Future<TestApp> start(
    WidgetTester tester, {
    RemoteAppConfig config = _pushOn,
    bool signedIn = true,
    Map<String, Object> prefs = const {},
    String locale = 'ar',
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale, ...prefs});
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = MemorySessionStore();
    if (signedIn) store.write(StoredSession(token: '7|abc', user: user));
    final app = await pumpTestApp(
      tester,
      config: config,
      store: store,
      overrides: [pushServiceProvider.overrideWithValue(service)],
    );
    opened = app;
    return app;
  }

  MockPushTokensRepository tokens(TestApp app) =>
      app.container.read(pushTokensRepositoryProvider)
          as MockPushTokensRepository;

  Future<void> frames(WidgetTester tester, [int count = 6]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Opens 06 for [orderId], as checkout does after `POST /orders`; with
  /// [own] `false`, as a link to that order does.
  Future<void> openPending(TestApp app, int orderId, {bool own = true}) async {
    app.router.go('/store');
    await frames(app.tester, 2);
    if (own) app.container.read(ownNewOrdersProvider.notifier).add(orderId);
    unawaited(app.router.push('/checkout/pending/$orderId'));
    await frames(app.tester);
  }

  Finder sheet() => find.byType(PushPermissionSheet);

  Finder row() => find.byType(PushSettingsTile);

  /// The row's on/off value.
  Finder rowValue(String value) =>
      find.descendant(of: row(), matching: find.text(value));

  Finder banner() => find.byKey(const ValueKey('pushOrderBanner'));

  /// Opens Order details for [orderId].
  Future<void> openDetails(TestApp app, int orderId) async {
    app.router.go('/store');
    await frames(app.tester, 2);
    app.router.go('/esims/$orderId');
    await frames(app.tester);
  }

  /// Back in the app, as after the phone's settings.
  void resume(WidgetTester tester) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  group('the explanation sheet on 06', () {
    flow('"آه، خبّروني": the system prompt, then registers', (tester) async {
      final app = await start(tester);
      await openPending(app, 1201);
      expect(find.byType(PaymentPendingPage), findsOneWidget);
      expect(sheet(), findsOneWidget);
      expect(find.text('بدك نخبرك لما تجهز شريحتك؟'), findsOneWidget);
      expect(find.text('آه، خبّروني'), findsOneWidget);
      expect(find.text('مش هلّق'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pushAskYes')));
      await frames(tester);
      expect(sheet(), findsNothing);
      expect(service.prompts, 1);
      expect(tokens(app).registrations, hasLength(1));
      expect(tokens(app).registrations.single.locale, 'ar');

      // Never again, even for another order.
      await openPending(app, 1202);
      expect(sheet(), findsNothing);
      expect(service.prompts, 1);
    });

    flow('denied at the system prompt: never again, the row says off', (
      tester,
    ) async {
      service.grantOnRequest = false;
      final app = await start(tester);
      await openPending(app, 1201);
      await tester.tap(find.byKey(const ValueKey('pushAskYes')));
      await frames(tester);
      expect(tokens(app).calls, isEmpty);

      await openPending(app, 1202);
      expect(sheet(), findsNothing);
      app.router.go('/account');
      await frames(tester);
      expect(rowValue('مطفية'), findsOneWidget);
    });

    flow('"مش هلّق" asks again at the next order, on two orders at most', (
      tester,
    ) async {
      final app = await start(tester);
      await openPending(app, 1201);
      await tester.tap(find.byKey(const ValueKey('pushAskNotNow')));
      await frames(tester);
      expect(service.prompts, 0);

      // The same order again: no sheet.
      await openPending(app, 1201);
      expect(sheet(), findsNothing);

      // The next order: once more.
      await openPending(app, 1202);
      expect(sheet(), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pushAskNotNow')));
      await frames(tester);

      // Never a third time; the row can still prompt.
      await openPending(app, 1203);
      expect(sheet(), findsNothing);
      expect(service.prompts, 0);
      expect(app.container.read(pushPermissionProvider).notNowCount, 2);
      app.router.go('/account');
      await frames(tester);
      await tester.tap(row());
      await frames(tester);
      expect(service.prompts, 1);
      expect(rowValue('شغّالة'), findsOneWidget);
    });

    flow('06 opened from a link asks nothing and uses up no ask', (
      tester,
    ) async {
      final app = await start(tester);
      await openPending(app, 1201, own: false);
      expect(find.byType(PaymentPendingPage), findsOneWidget);
      expect(sheet(), findsNothing);
      await openPending(app, 1202, own: false);
      expect(sheet(), findsNothing);
      final state = app.container.read(pushPermissionProvider);
      expect(state.notNowCount, 0);
      expect(state.lastAskedOrderId, isNull);
      expect(service.prompts, 0);

      // The customer's own order still asks.
      await openPending(app, 1202);
      expect(sheet(), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pushAskNotNow')));
      await frames(tester);
    });

    flow('already allowed: no sheet, registers', (tester) async {
      service.setAllowed(true);
      final app = await start(tester);
      await openPending(app, 1201);
      expect(sheet(), findsNothing);
      expect(tokens(app).registrations, hasLength(1));
    });

    flow('flag off: no sheet, nothing registered', (tester) async {
      final app = await start(tester, config: _pushOff);
      await openPending(app, 1201);
      expect(sheet(), findsNothing);
      expect(tokens(app).calls, isEmpty);
      expect(service.setUps, isEmpty);
    });

    flow('English', (tester) async {
      final app = await start(tester, locale: 'en');
      await openPending(app, 1201);
      expect(
        find.text('Want us to tell you when your eSIM is ready?'),
        findsOneWidget,
      );
      expect(find.text('Yes, notify me'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
    });
  });

  group('the حسابي Notifications row', () {
    final promptShown = {PushPermissionNotifier.promptShownKey: true};

    Future<TestApp> account(
      WidgetTester tester, {
      RemoteAppConfig config = _pushOn,
      bool signedIn = true,
      Map<String, Object> prefs = const {},
      String locale = 'ar',
    }) async {
      final app = await start(
        tester,
        config: config,
        signedIn: signedIn,
        prefs: prefs,
        locale: locale,
      );
      app.router.go('/account');
      await frames(tester);
      return app;
    }

    flow('off, never prompted: the system prompt, then on and registered', (
      tester,
    ) async {
      final app = await account(tester);
      expect(row(), findsOneWidget);
      expect(find.text('الإشعارات'), findsOneWidget);
      expect(rowValue('مطفية'), findsOneWidget);

      await tester.tap(row());
      await frames(tester);
      expect(service.prompts, 1);
      expect(service.settingsOpened, 0);
      expect(rowValue('شغّالة'), findsOneWidget);
      expect(tokens(app).registrations, hasLength(1));

      // On: opens the phone's settings to manage them.
      await tester.tap(row());
      await tester.pump();
      expect(service.settingsOpened, 1);
      expect(service.prompts, 1);
    });

    flow('denied at the prompt: the next tap opens the settings', (
      tester,
    ) async {
      service.grantOnRequest = false;
      await account(tester);
      await tester.tap(row());
      await frames(tester);
      expect(service.prompts, 1);
      expect(rowValue('مطفية'), findsOneWidget);

      await tester.tap(row());
      await tester.pump();
      expect(service.prompts, 1);
      expect(service.settingsOpened, 1);
    });

    flow('prompt already shown: opens the settings; on after resume', (
      tester,
    ) async {
      final app = await account(tester, prefs: promptShown);
      await tester.tap(row());
      await tester.pump();
      expect(service.settingsOpened, 1);
      expect(service.prompts, 0);

      // Turned on in the settings, back in the app.
      service.setAllowed(true);
      resume(tester);
      await frames(tester);
      expect(rowValue('شغّالة'), findsOneWidget);
      expect(tokens(app).registrations, hasLength(1));

      // And off again.
      service.setAllowed(false);
      resume(tester);
      await frames(tester);
      expect(rowValue('مطفية'), findsOneWidget);
    });

    flow('allowed: on', (tester) async {
      service.setAllowed(true);
      await account(tester);
      expect(rowValue('شغّالة'), findsOneWidget);
    });

    flow('hidden with the flag off', (tester) async {
      await account(tester, config: _pushOff);
      expect(row(), findsNothing);
    });

    flow('hidden for a guest', (tester) async {
      await account(tester, signedIn: false);
      expect(row(), findsNothing);
    });

    flow('English', (tester) async {
      await account(tester, locale: 'en');
      expect(find.text('Notifications'), findsOneWidget);
      expect(rowValue('Off'), findsOneWidget);
    });
  });

  group('the order banner', () {
    Future<TestApp> details(
      WidgetTester tester,
      int orderId, {
      RemoteAppConfig config = _pushOn,
      Map<String, Object> prefs = const {},
      String locale = 'ar',
    }) async {
      final app = await start(
        tester,
        config: config,
        prefs: prefs,
        locale: locale,
      );
      await openDetails(app, orderId);
      return app;
    }

    for (final (orderId, what) in [
      (1201, 'awaiting the CliQ transfer'),
      (1202, 'processing'),
      (1204, 'ready, being prepared'),
    ]) {
      flow('shown while $what', (tester) async {
        await details(tester, orderId);
        expect(banner(), findsOneWidget);
        expect(
          find.text('فعّل الإشعارات عشان نخبرك أول ما تجهز شريحتك'),
          findsOneWidget,
        );
      });
    }

    for (final (orderId, what) in [
      (1203, 'ready to install'),
      (1205, 'active'),
      (1212, 'placed by an agent'),
    ]) {
      flow('hidden when $what', (tester) async {
        await details(tester, orderId);
        expect(find.byType(EsimDetailsPage), findsOneWidget);
        expect(banner(), findsNothing);
      });
    }

    flow('hidden while allowed; back once turned off in the settings', (
      tester,
    ) async {
      service.setAllowed(true);
      await details(tester, 1201);
      expect(banner(), findsNothing);
      service.setAllowed(false);
      resume(tester);
      await frames(tester);
      expect(banner(), findsOneWidget);
    });

    flow('hidden with the flag off', (tester) async {
      await details(tester, 1201, config: _pushOff);
      expect(banner(), findsNothing);
    });

    flow('the button prompts, and the banner goes once on', (tester) async {
      final app = await details(tester, 1202);
      await tester.tap(find.byKey(const ValueKey('pushOrderBannerAction')));
      await frames(tester);
      expect(service.prompts, 1);
      expect(banner(), findsNothing);
      expect(tokens(app).registrations, hasLength(1));
    });

    flow('after the prompt was shown, the button opens the settings', (
      tester,
    ) async {
      await details(
        tester,
        1202,
        prefs: {PushPermissionNotifier.promptShownKey: true},
      );
      await tester.tap(banner());
      await tester.pump();
      expect(service.settingsOpened, 1);
      expect(service.prompts, 0);

      service.setAllowed(true);
      resume(tester);
      await frames(tester);
      expect(banner(), findsNothing);
    });

    flow('dismissed: never again for that order, still for others', (
      tester,
    ) async {
      final app = await details(tester, 1202);
      await tester.tap(find.byKey(const ValueKey('pushOrderBannerDismiss')));
      await frames(tester);
      expect(banner(), findsNothing);
      expect(service.prompts, 0);
      expect(
        app.container
            .read(sharedPreferencesProvider)
            .getStringList(PushBannerDismissals.key),
        ['1202'],
      );

      await openDetails(app, 1201);
      expect(banner(), findsOneWidget);
      await openDetails(app, 1202);
      expect(banner(), findsNothing);
    });

    flow('dismissed before (stored): stays hidden', (tester) async {
      await details(
        tester,
        1202,
        prefs: {
          PushBannerDismissals.key: ['1202'],
        },
      );
      expect(banner(), findsNothing);
    });

    flow('English', (tester) async {
      await details(tester, 1201, locale: 'en');
      expect(
        find.text('Get notified the moment your eSIM is ready'),
        findsOneWidget,
      );
      expect(find.text('Turn on'), findsOneWidget);
      expect(find.byTooltip('Dismiss'), findsOneWidget);
    });
  });

  group('channels and foreground pushes', () {
    flow('channels in the app language, renamed after a switch', (
      tester,
    ) async {
      final app = await start(tester);
      expect(service.setUps.last.orders, 'الطلبات');
      expect(service.setUps.last.usage, 'الاستهلاك');
      await app.container
          .read(localeProvider.notifier)
          .setLocale(const Locale('en'));
      await frames(tester);
      expect(service.setUps.last.orders, 'Orders');
      expect(service.setUps.last.usage, 'Usage');
    });

    flow('a foreground push is shown on its channel', (tester) async {
      await start(tester);
      final push = PushMessage.fromData(
        {'type': 'order', 'event': 'data_low', 'order_id': '1205'},
        title: 'باقتك قرّبت تخلص',
        body: 'ضايلك 512 MB بس من باقة تركيا.',
      );
      service.emitForeground(push);
      await frames(tester, 2);
      expect(service.shown, [push]);
      expect(service.shown.single.channel, PushChannel.usage);
    });
  });

  group('a tapped push opens its order', () {
    Future<void> expectDetails(WidgetTester tester, int orderId) async {
      await frames(tester);
      final page = tester.widget<EsimDetailsPage>(find.byType(EsimDetailsPage));
      expect(page.orderId, orderId);
    }

    for (final event in [
      'esim_ready',
      'payment_reminder',
      'order_rejected',
      'order_cancelled',
      'order_failed',
      'data_low',
      'topup_ready',
      'expiry_reminder', // Not in this version: still opens the order.
    ]) {
      flow('$event (in the background)', (tester) async {
        await start(tester);
        service.emitTap(
          PushMessage.fromData({
            'type': 'order',
            'event': event,
            'order_id': '1205',
          }),
        );
        await expectDetails(tester, 1205);
      });
    }

    flow('the tap that started the app (killed)', (tester) async {
      service.initial = PushMessage.fromData({
        'type': 'order',
        'event': 'esim_ready',
        'order_id': '1203',
      });
      await start(tester);
      await expectDetails(tester, 1203);
    });

    flow('works with the flag off too', (tester) async {
      await start(tester, config: _pushOff);
      service.emitTap(PushMessage.fromData({'order_id': '1205'}));
      await expectDetails(tester, 1205);
    });

    flow('without an order_id: just opens the app', (tester) async {
      final app = await start(tester);
      final before = app.location;
      service.emitTap(PushMessage.fromData({'event': 'something'}));
      await frames(tester);
      expect(find.byType(EsimDetailsPage), findsNothing);
      expect(app.location, before);
    });

    flow('signed out: login first, then the order', (tester) async {
      final app = await start(tester, signedIn: false);
      service.emitTap(PushMessage.fromData({'order_id': '1205'}));
      await frames(tester);
      final login = Uri.parse(app.location);
      expect(login.path, '/auth/login');
      expect(login.queryParameters['from'], '/esims/1205');
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      final code = locale.languageCode;

      flow('06 with the explanation sheet, $code', (tester) async {
        final app = await start(tester, locale: code);
        await openPending(app, 1201);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/06_push_ask_$code.png'),
        );
      });

      flow('11 with notifications off, $code', (tester) async {
        final app = await start(tester, locale: code);
        app.router.go('/account');
        await frames(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/11_profile_push_off_$code.png'),
        );
      });

      flow('11 with notifications on, $code', (tester) async {
        service.setAllowed(true);
        final app = await start(tester, locale: code);
        app.router.go('/account');
        await frames(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/11_profile_push_on_$code.png'),
        );
      });

      flow('11.1.1a with the notifications banner, $code', (tester) async {
        final app = await start(tester, locale: code);
        await openDetails(app, 1201);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            '../../goldens/11.1.1a_order_pending_push_banner_$code.png',
          ),
        );
      });

      flow('11.1.1b preparing with the notifications banner, $code', (
        tester,
      ) async {
        final app = await start(tester, locale: code);
        await openDetails(app, 1204);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            '../../goldens/11.1.1b_order_preparing_push_banner_$code.png',
          ),
        );
      });
    }
  });
}
