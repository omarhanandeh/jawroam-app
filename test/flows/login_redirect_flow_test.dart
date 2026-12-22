// After a successful login the app leaves the login screen for where the
// user came from, with the real API's flags (push and the inbox on) and the
// real Dio repositories: from حسابي, the Store header, the inbox route,
// checkout and a tapped push; and a sign-up started from the Store header.
//
// The Store header *pushes* Login over the Store. A refresh re-runs the
// redirect only on the base location, so a pushed Login (or Register) was
// left on screen after signing in (fixed 2026-12-22, `_afterSignIn` in
// router.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/push/push_message.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/auth/presentation/verify_otp_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'fixture_server.dart';
import 'flow_helpers.dart';

const _live = RemoteAppConfig(
  features: FeatureFlags(pushNotifications: true, notificationsInbox: true),
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

void main() {
  late FixtureServer server;
  late MockPushService push;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    push = MockPushService()..setAllowed(true);
    server = FixtureServer({
      'POST /auth/login': 'auth_login.json',
      'GET /auth/me': 'auth_me.json',
      'GET /home': 'home.json',
      'GET /devices/check': 'devices_check_unknown.json',
      'GET /esims': 'esims_list.json',
      'GET /esims/1203': 'esim_ready.json',
      'GET /tutorials': 'tutorials_install_android.json',
      'GET /notifications': 'notifications.json',
      'GET /checkout/options': 'checkout_options.json',
      'GET /destinations/turkey': 'destination_country.json',
      'POST /push-tokens': 'empty_ok.json',
    });
  });

  Future<TestApp> start(WidgetTester tester) async {
    usePhoneScreen(tester);
    final app = await pumpTestApp(
      tester,
      config: _live,
      settle: false,
      overrides: [
        ...server.overrides,
        pushServiceProvider.overrideWithValue(push),
      ],
    );
    await settle(tester);
    return app;
  }

  Future<void> logIn(WidgetTester tester) async {
    expect(find.byType(LoginPage), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '0791234567');
    await tester.enterText(fields.at(1), 'secret123');
    await tester.pump();
    await tapAndSettle(tester, button('تسجيل الدخول'));
  }

  Future<void> expectLeft(TestApp app, String location) async {
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);
    expect(find.byType(LoginPage), findsNothing, reason: 'still on login');
    expect(top(app), location);
  }

  testWidgets('from حسابي', (tester) async {
    final app = await start(tester);
    await tapAndSettle(tester, find.text('حسابي'));
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(GuestLoginPrompt),
        matching: button('تسجيل الدخول'),
      ),
    );
    await logIn(tester);
    await expectLeft(app, '/account');
    await leave(app);
  });

  testWidgets('from the Store header', (tester) async {
    final app = await start(tester);
    await tapAndSettle(tester, find.text('تسجيل الدخول').first);
    await logIn(tester);
    await expectLeft(app, '/store');
    await leave(app);
  });

  testWidgets('from the inbox route (a guest is sent to login)', (
    tester,
  ) async {
    final app = await start(tester);
    app.router.go('/store/notifications');
    await settle(tester);
    await logIn(tester);
    await expectLeft(app, '/store/notifications');
    await leave(app);
  });

  testWidgets('from checkout', (tester) async {
    final app = await start(tester);
    const checkout = '/checkout?package_id=101&days=7&slug=turkey';
    app.router.go(checkout);
    await settle(tester);
    await logIn(tester);
    await expectLeft(app, checkout);
    await leave(app);
  });

  testWidgets('from a tapped push', (tester) async {
    final app = await start(tester);
    push.emitTap(const PushMessage(orderId: 1203, event: 'esim_ready'));
    await settle(tester);
    await logIn(tester);
    await expectLeft(app, '/esims/1203');
    await leave(app);
  });

  testWidgets('sign-up from the Store header (mock API)', (tester) async {
    usePhoneScreen(tester);
    final app = await pumpTestApp(tester, config: _live);
    await tapAndSettle(tester, find.text('تسجيل الدخول').first);
    await tapAndSettle(tester, find.text('أنشئ حساب جديد'));
    expect(find.byType(RegisterPage), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Lina Haddad');
    await tester.enterText(fields.at(1), 'lina@example.com');
    await tester.enterText(fields.at(2), '0795550101');
    await tester.enterText(fields.at(3), 'travel2026');
    await tester.enterText(fields.at(4), 'travel2026');
    await tapAndSettle(tester, find.byType(Checkbox));
    await tapAndSettle(tester, button('إنشاء حساب'));
    await tapAndSettle(tester, button('أرسل الرمز'));
    expect(find.byType(VerifyOtpPage), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('otpField')), '482913');
    await tapAndSettle(tester, button('تأكيد'));

    expect(app.container.read(sessionProvider).isSignedIn, isTrue);
    expect(find.byType(VerifyOtpPage), findsNothing);
    expect(find.byType(RegisterPage), findsNothing);
    expect(find.byType(LoginPage), findsNothing);
    expect(top(app), '/store');
    await leave(app);
  });
}
