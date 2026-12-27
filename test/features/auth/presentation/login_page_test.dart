import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/auth/presentation/login_controller.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:jawroam_app/features/legal/presentation/legal_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

Finder get _phone => find.byType(TextField).at(0);
Finder get _password => find.byType(TextField).at(1);

AppButton _button(WidgetTester tester) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, 'تسجيل الدخول'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, MemorySessionStore)> open(
    WidgetTester tester, {
    String location = '/auth/login?from=%2Fesims',
  }) async {
    useGoldenPhone(tester);
    final store = MemorySessionStore();
    final app = await pumpTestApp(
      tester,
      overrides: noOrdersOverrides,
      store: store,
      config: _config,
    );
    await app.go(location);
    return (app, store);
  }

  Future<void> logIn(
    WidgetTester tester, {
    String phone = '0791234567',
    String password = 'secret123',
  }) async {
    await tester.enterText(_phone, phone);
    await tester.enterText(_password, password);
    await tester.pump();
    await tester.tap(find.widgetWithText(AppButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the form, links and pill; no "remember me"', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('أهلاً فيك من جديد'), findsOneWidget);
    expect(find.text('رقم الهاتف'), findsOneWidget);
    expect(find.text('+962'), findsOneWidget);
    expect(find.text('نسيت كلمة السر؟'), findsOneWidget);
    expect(find.text('أنشئ حساب جديد'), findsOneWidget);
    expect(find.textContaining('الشروط', findRichText: true), findsWidgets);
    expect(
      find.textContaining('سياسة الخصوصية', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('EN'), findsOneWidget);
    expect(find.text('تذكرني'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('a tap with fields missing says what each one needs', (
    tester,
  ) async {
    await open(tester);
    final button = find.widgetWithText(AppButton, 'تسجيل الدخول');
    expect(_button(tester).onPressed, isNotNull, reason: 'never disabled');
    expect(find.text('اكتب رقم موبايلك'), findsNothing);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('اكتب رقم موبايلك'), findsOneWidget);
    expect(find.text('اكتب كلمة السر'), findsOneWidget);
    expect(_button(tester).onPressed, isNotNull);
    expect(find.byType(LoginPage), findsOneWidget, reason: 'nothing sent');

    // Each line follows its field once the button was tapped.
    await tester.enterText(_phone, '79123');
    await tester.enterText(_password, 'x');
    await tester.pump();
    expect(
      find.text('دخّل رقم موبايل أردني صحيح، مثل 79 123 4567'),
      findsOneWidget,
    );
    expect(find.text('اكتب كلمة السر'), findsNothing);
    await tester.enterText(_phone, '+962791234567');
    await tester.pump();
    expect(find.textContaining('دخّل رقم موبايل'), findsNothing);
  });

  testWidgets('"done" on the keyboard with a field missing says so too', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(_phone, '0791234567');
    await tester.showKeyboard(_password);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('اكتب كلمة السر'), findsOneWidget);
    expect(find.text('اكتب رقم موبايلك'), findsNothing);
  });

  testWidgets('success signs in and returns to from', (tester) async {
    final (app, store) = await open(tester);
    await logIn(tester);
    expect(app.location, '/esims');
    final session = app.container.read(sessionProvider);
    expect(session.isSignedIn, isTrue);
    expect(session.user!.phone, '+962791234567');
    expect(store.saved, isNotNull);
  });

  testWidgets('success without from goes to the Store', (tester) async {
    final (app, _) = await open(tester, location: '/auth/login');
    await logIn(tester);
    expect(app.location, '/store');
  });

  testWidgets('invalid_credentials shows an inline error', (tester) async {
    final (app, store) = await open(tester);
    await logIn(tester, password: 'wrong-pass');
    expect(find.text('رقم الهاتف أو كلمة السر غلط'), findsOneWidget);
    expect(app.location, startsWith('/auth/login'));
    expect(store.saved, isNull);

    // Editing a field clears it.
    await tester.enterText(_password, 'wrong-pass2');
    await tester.pump();
    expect(find.text('رقم الهاتف أو كلمة السر غلط'), findsNothing);
  });

  testWidgets('account_not_found: "Create account" opens sign-up with the '
      'phone, and editing the phone clears it', (tester) async {
    final (app, store) = await open(tester);
    await logIn(tester, phone: '790000007');
    const message = 'ما لقينا حساب بهالرقم. تأكد من الرقم أو اعمل حساب جديد.';
    final create = find.widgetWithText(AppButton, 'أنشئ حساب');
    expect(find.text(message), findsOneWidget);
    expect(store.saved, isNull);

    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);
    // The phone travels outside the location.
    expect(app.router.state.uri.toString(), '/auth/register?from=%2Fesims');
    expect(find.text('79 000 0007'), findsOneWidget);

    // Back: login as it was.
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text(message), findsOneWidget);
    await tester.enterText(_phone, '791234567');
    await tester.pump();
    expect(find.text(message), findsNothing);
    expect(create, findsNothing);
  });

  testWidgets('too_many_attempts shows the minutes left', (tester) async {
    final (_, store) = await open(tester);
    await logIn(tester, password: 'locked-pass');
    // retry_after 900 s → 15 minutes, in Western digits.
    expect(find.text('حاولت كثير. جرّب كمان 15 دقيقة'), findsOneWidget);
    expect(store.saved, isNull);
  });

  testWidgets('account_suspended shows the message and WhatsApp; no token', (
    tester,
  ) async {
    final (app, store) = await open(tester);
    await logIn(tester, phone: '790000009');
    expect(find.text('حسابك موقوف. تواصل معنا على واتساب.'), findsOneWidget);
    expect(find.byType(WhatsAppSupportCard), findsOneWidget);
    expect(app.container.read(sessionProvider).isSignedIn, isFalse);
    expect(store.saved, isNull);
  });

  testWidgets('opened after a suspension, it shows the server message', (
    tester,
  ) async {
    final (app, _) = await open(tester, location: '/store');
    // What Splash or the session interceptor leaves behind.
    await app.container
        .read(sessionProvider.notifier)
        .signIn(token: '1|x', user: _user);
    await app.container
        .read(sessionProvider.notifier)
        .expire(SignedOutReason.suspended, 'موقوف من الإدارة');
    await tester.pumpAndSettle();
    expect(app.location, contains('reason=suspended'));
    expect(find.text('موقوف من الإدارة'), findsOneWidget);
    expect(find.byType(WhatsAppSupportCard), findsOneWidget);
  });

  testWidgets('links: forgot, register (both keep from) and terms', (
    tester,
  ) async {
    final (app, _) = await open(tester);
    Future<String> pushedBy(Finder link) async {
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      final uri = app.router.state.uri.toString();
      app.router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget, reason: 'back to login');
      return uri;
    }

    expect(
      await pushedBy(find.text('نسيت كلمة السر؟')),
      '/auth/forgot?from=%2Fesims',
    );
    expect(
      await pushedBy(find.text('أنشئ حساب جديد')),
      '/auth/register?from=%2Fesims',
    );

    // The terms link is a span in the legal line: tap its text.
    await tester.ensureVisible(find.byType(RichText).last);
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('الشروط'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<LegalPage>(find.byType(LegalPage)).doc,
      LegalDoc.terms,
    );
  });

  testWidgets('the language pill switches to English', (tester) async {
    await open(tester);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('ع'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Log in'), findsOneWidget);
  });

  testWidgets('back without a page below goes to a guest-safe from', (
    tester,
  ) async {
    final (app, _) = await open(tester);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(app.location, '/esims');
  });

  testWidgets('back from a login for an [auth] route goes to the Store', (
    tester,
  ) async {
    final (app, _) = await open(
      tester,
      location: AppRoutes.loginLocation(from: '/checkout?package_id=3&days=7'),
    );
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(app.location, '/store');
  });

  group('LoginController.errorFor', () {
    test('maps each code', () {
      expect(
        LoginController.errorFor(
          const ApiException(errorCode: 'invalid_credentials'),
        ),
        const LoginInvalidCredentials(),
      );
      expect(
        LoginController.errorFor(
          const ApiException(
            errorCode: 'too_many_attempts',
            data: {'retry_after': 61},
          ),
        ),
        const LoginLocked(2),
      );
      expect(
        LoginController.errorFor(
          const ApiException(errorCode: 'account_suspended', message: 'm'),
        ),
        const LoginSuspended('m'),
      );
      expect(
        LoginController.errorFor(
          const ApiException(errorCode: 'account_not_found', message: 'm'),
        ),
        const LoginAccountNotFound('m'),
      );
      expect(
        LoginController.errorFor(const ApiException(errorCode: 'server_error')),
        isA<LoginFailed>(),
      );
    });

    test('minutes round up, default 15', () {
      expect(LoginLocked.minutesFor(900), 15);
      expect(LoginLocked.minutesFor(30), 1);
      expect(LoginLocked.minutesFor(null), 15);
      expect(LoginLocked.minutesFor(0), 15);
    });
  });
}

const _user = User(
  id: 1,
  name: 'Omar Ali',
  initials: 'OA',
  email: null,
  phone: '+962791234567',
  phoneVerified: true,
  locale: 'ar',
  createdAt: null,
);
