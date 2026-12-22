// The notifications inbox (11.7) in the running app on the mock API: the
// bells on 01a and حسابي behind `features.notifications_inbox`, the groups,
// server texts, unread tint and dots, the tabs, marking read, paging, the
// empty states, the count on resume and on a push, both directions, and
// golden images compared with Stitch `ac577a51` (11.7) and `28155919` (01a).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/push/push_message.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/notifications/data/notifications_repository.dart';
import 'package:jawroam_app/features/notifications/presentation/notification_card.dart';
import 'package:jawroam_app/features/notifications/presentation/notifications_page.dart';
import 'package:jawroam_app/features/notifications/presentation/unread_count.dart';
import 'package:jawroam_app/features/store/presentation/store_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../flows/flow_helpers.dart';
import '../../helpers/golden.dart';
import '../../helpers/test_app.dart';

const _support = SupportInfo(whatsappUrl: 'https://wa.me/962790000000');
const _inboxOn = RemoteAppConfig(
  features: FeatureFlags(notificationsInbox: true),
  support: _support,
);
const _inboxOff = RemoteAppConfig(support: _support);

// Entry ids from the fixtures: the two unread ones (esim_ready on 1203 and
// data_low on 1205).
const _readyId = '7b5d8eb6-6b84-5905-bdbc-d19caed6c636';
const _dataLowId = 'e7ff8a37-db44-5aaa-9e25-914ddecb26c3';

void main() {
  late User user;
  late MockPushService push;
  // A fixed local morning, so the groups and times never change.
  final now = DateTime(2026, 12, 22, 9);
  TestApp? opened;

  setUp(() {
    push = MockPushService();
    opened = null;
  });

  void flow(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      user = await fixtureUser(tester);
      await body(tester);
      if (opened != null) await leave(opened!);
    });
  }

  Future<TestApp> start(
    WidgetTester tester, {
    RemoteAppConfig config = _inboxOn,
    bool signedIn = true,
    String locale = 'ar',
    String? phone,
    Size size = const Size(390, 1400),
    double ratio = 1,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final who = phone == null ? user : user.copyWith(phone: phone);
    final app = await pumpTestApp(
      tester,
      config: config,
      store: signedIn ? signedInStore(who) : null,
      settle: false,
      overrides: [
        inboxClockProvider.overrideWithValue(() => now),
        mockInboxBookProvider.overrideWithValue(MockInboxBook(now: () => now)),
        pushServiceProvider.overrideWithValue(push),
      ],
    );
    opened = app;
    await settle(tester);
    return app;
  }

  Finder bell() => find.byKey(const ValueKey('notificationBell'));
  Finder badge() => find.byKey(const ValueKey('notificationBellBadge'));
  Finder badgeText(String count) =>
      find.descendant(of: badge(), matching: find.text('\u2066$count\u2069'));
  Finder dots() => find.byKey(const ValueKey('notificationUnreadDot'));
  Finder card(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byType(NotificationCard),
  );

  Finder entry(String id) => find.byKey(ValueKey('notification-$id'));

  Future<void> openInbox(TestApp app, {String from = '/store'}) async {
    app.router.go(from);
    await settle(app.tester);
    await tapAndSettle(app.tester, bell());
  }

  flow('flag off: no bell, and the inbox route goes back to its tab', (
    tester,
  ) async {
    final app = await start(tester, config: _inboxOff);
    expect(find.byType(StorePage), findsOneWidget);
    expect(bell(), findsNothing);
    app.router.go('/account');
    await settle(tester);
    expect(bell(), findsNothing);

    app.router.go('/account/notifications');
    await settle(tester);
    expect(app.location, '/account');
    app.router.go('/store/notifications');
    await settle(tester);
    expect(app.location, '/store');
  });

  flow('a guest sees no bell, and the inbox asks to sign in', (tester) async {
    final app = await start(tester, signedIn: false);
    expect(find.text('تسجيل الدخول'), findsWidgets);
    expect(bell(), findsNothing);
    app.router.go('/store/notifications');
    await settle(tester);
    expect(app.router.state.uri.path, '/auth/login');
    expect(
      app.router.state.uri.queryParameters['from'],
      '/store/notifications',
    );
  });

  flow('the 01a bell shows the count and opens the inbox in the Store tab', (
    tester,
  ) async {
    final app = await start(tester);
    expect(bell(), findsOneWidget);
    expect(badgeText('2'), findsOneWidget);
    expect(tester.getSemantics(bell()).label, 'الإشعارات، إشعارين مش مقروءين');

    await tapAndSettle(tester, bell());
    expect(top(app), '/store/notifications');
    expect(find.byType(NotificationsPage), findsOneWidget);

    // The groups, with the server's texts as they come.
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('أمس'), findsWidgets);
    expect(find.text('سابقاً'), findsOneWidget);
    expect(entry(_readyId), findsOneWidget);
    expect(
      find.descendant(of: entry(_readyId), matching: find.text('شريحتك جاهزة')),
      findsOneWidget,
    );
    expect(find.text('قبل 15 دقيقة'), findsOneWidget);
    expect(find.text('باقتك قرّبت تخلص'), findsOneWidget);
    expect(dots(), findsNWidgets(2));
    expect(find.text('غير مقروءة (\u20662\u2069)'), findsOneWidget);
    expect(find.text('تحديد الكل كمقروء'), findsOneWidget);
  });

  flow('tapping an unread card marks it read and opens its order', (
    tester,
  ) async {
    final app = await start(tester);
    await openInbox(app);
    await tapAndSettle(tester, entry(_readyId));
    expect(app.location, '/esims/1203');
    expect(
      app.container.read(mockInboxBookProvider).read.keys,
      contains(_readyId),
    );
    expect(app.container.read(unreadNotificationsProvider), 1);

    // Back in the Store tab, the inbox is still open, with the entry read.
    app.router.go('/store/notifications');
    await settle(tester);
    expect(dots(), findsOneWidget);
    expect(find.text('غير مقروءة (\u20661\u2069)'), findsOneWidget);
  });

  flow('the next page loads; an unknown event shows its own texts', (
    tester,
  ) async {
    final app = await start(tester);
    await openInbox(app);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await settle(tester);
    // `expiry_reminder` isn't an event this version knows.
    expect(find.text('باقتك بتخلص بكرا'), findsOneWidget);
    expect(find.text('عندك إشعار جديد'), findsOneWidget);

    // An entry without an order stays on the inbox.
    await tapAndSettle(tester, card('عندك إشعار جديد'));
    expect(top(app), '/store/notifications');

    await tapAndSettle(tester, card('باقتك بتخلص بكرا'));
    expect(app.location, '/esims/1207');
  });

  flow('Unread lists only unread; mark all read empties it', (tester) async {
    final app = await start(tester);
    await openInbox(app);
    await tapAndSettle(tester, find.text('غير مقروءة (\u20662\u2069)'));
    expect(find.byType(NotificationCard), findsNWidgets(2));

    await tapAndSettle(tester, find.text('تحديد الكل كمقروء'));
    expect(find.text('ما في إشعارات جديدة'), findsOneWidget);
    expect(find.text('غير مقروءة (\u20660\u2069)'), findsOneWidget);
    expect(app.container.read(unreadNotificationsProvider), 0);
    final markAll = tester.widget<TextButton>(
      find.byKey(const ValueKey('markAllRead')),
    );
    expect(markAll.onPressed, isNull);

    await tapAndSettle(tester, find.text('الكل'));
    expect(dots(), findsNothing);
    app.router.pop();
    await settle(tester);
    expect(badge(), findsNothing);
  });

  flow('empty states on both tabs', (tester) async {
    final app = await start(tester, phone: '+962790000006');
    expect(badge(), findsNothing);
    await openInbox(app);
    expect(find.text('ما عندك إشعارات لسا'), findsOneWidget);
    await tapAndSettle(tester, find.text('غير مقروءة (\u20660\u2069)'));
    expect(find.text('ما في إشعارات جديدة'), findsOneWidget);
  });

  flow('the count is read again on resume and when a push arrives', (
    tester,
  ) async {
    final app = await start(tester);
    expect(badgeText('2'), findsOneWidget);
    final book = app.container.read(mockInboxBookProvider);

    // Read elsewhere (another phone): the bell follows on resume.
    book.read[_readyId] = now;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(badgeText('1'), findsOneWidget);

    // And when a push arrives in the foreground.
    book.read[_dataLowId] = now;
    push.emitForeground(const PushMessage(orderId: 1205, event: 'data_low'));
    await settle(tester);
    expect(badge(), findsNothing);
  });

  flow('the حسابي bell opens the inbox in that tab', (tester) async {
    final app = await start(tester);
    app.router.go('/account');
    await settle(tester);
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(badgeText('2'), findsOneWidget);
    await tapAndSettle(tester, bell());
    expect(top(app), '/account/notifications');
    expect(entry(_readyId), findsOneWidget);
  });

  flow('English: LTR with the English texts', (tester) async {
    final app = await start(tester, locale: 'en');
    await openInbox(app);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Your eSIM is ready'), findsWidgets);
    expect(find.text('15 minutes ago'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Unread (\u20662\u2069)'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(NotificationsPage))),
      TextDirection.ltr,
    );
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      final code = locale.languageCode;

      Future<TestApp> phone(WidgetTester tester, {String? number}) => start(
        tester,
        locale: code,
        phone: number,
        size: goldenPhoneSize,
        ratio: goldenPixelRatio,
      );

      flow('11.7, $code', (tester) async {
        final app = await phone(tester);
        await openInbox(app, from: '/account');
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/11.7_notifications_$code.png'),
        );
      });

      flow('11.7 unread empty, $code', (tester) async {
        final app = await phone(tester, number: '+962790000006');
        await openInbox(app, from: '/account');
        await tapAndSettle(
          tester,
          find.text(
            code == 'ar'
                ? 'غير مقروءة (\u20660\u2069)'
                : 'Unread (\u20660\u2069)',
          ),
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            '../../goldens/11.7_notifications_unread_empty_$code.png',
          ),
        );
      });

      flow('01a with the bell, $code', (tester) async {
        await phone(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/01a_store_bell_$code.png'),
        );
      });

      flow('11 with the bell, $code', (tester) async {
        final app = await phone(tester);
        app.router.go('/account');
        await settle(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../../goldens/11_profile_bell_$code.png'),
        );
      });
    }
  });
}
