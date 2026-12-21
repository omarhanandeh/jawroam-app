// Phase 6 in the running app, with the mock push service: the explanation
// sheet on 06 (T-6.5), the حسابي hint (T-6.8), the channels (T-6.4), and
// the tapped push opening its order (T-6.7, generic on any order_id).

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
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/esims/presentation/esim_details_page.dart';
import 'package:jawroam_app/features/notifications/data/push_tokens_repository.dart';
import 'package:jawroam_app/features/notifications/presentation/push_off_hint.dart';
import 'package:jawroam_app/features/notifications/presentation/push_permission_sheet.dart';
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

  /// Opens 06 for [orderId], as checkout does after `POST /orders`.
  Future<void> openPending(TestApp app, int orderId) async {
    app.router.go('/store');
    await frames(app.tester, 2);
    unawaited(app.router.push('/checkout/pending/$orderId'));
    await frames(app.tester);
  }

  Finder sheet() => find.byType(PushPermissionSheet);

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

    flow('denied at the system prompt: never again, the hint shows', (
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
      expect(find.byKey(const ValueKey('pushOffHint')), findsOneWidget);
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

      // Never a third time; the hint shows instead.
      await openPending(app, 1203);
      expect(sheet(), findsNothing);
      expect(service.prompts, 0);
      expect(app.container.read(pushPermissionProvider).notNowCount, 2);
      app.router.go('/account');
      await frames(tester);
      expect(find.byKey(const ValueKey('pushOffHint')), findsOneWidget);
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

  group('the حسابي hint', () {
    final doneAsking = {PushPermissionNotifier.promptShownKey: true};

    flow('shown when off and done asking; opens the settings; hides on', (
      tester,
    ) async {
      final app = await start(tester, prefs: doneAsking);
      app.router.go('/account');
      await frames(tester);
      expect(find.byType(PushOffHint), findsOneWidget);
      expect(find.text('الإشعارات مطفية'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pushOffAction')));
      await tester.pump();
      expect(service.settingsOpened, 1);

      // Turned on in the settings, back in the app.
      service.setAllowed(true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(tester);
      expect(find.byType(PushOffHint), findsNothing);
      expect(tokens(app).registrations, hasLength(1));
    });

    flow('hidden while the app may still ask', (tester) async {
      final app = await start(tester);
      app.router.go('/account');
      await frames(tester);
      expect(find.byType(PushOffHint), findsNothing);
    });

    flow('hidden with the flag off', (tester) async {
      final app = await start(tester, config: _pushOff, prefs: doneAsking);
      app.router.go('/account');
      await frames(tester);
      expect(find.byType(PushOffHint), findsNothing);
    });

    flow('hidden for a guest', (tester) async {
      final app = await start(tester, signedIn: false, prefs: doneAsking);
      app.router.go('/account');
      await frames(tester);
      expect(find.byType(PushOffHint), findsNothing);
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

      flow('11 with the notifications-off hint, $code', (tester) async {
        final app = await start(
          tester,
          locale: code,
          prefs: {PushPermissionNotifier.promptShownKey: true},
        );
        app.router.go('/account');
        await frames(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/11_profile_push_off_$code.png'),
        );
      });
    }
  });
}
