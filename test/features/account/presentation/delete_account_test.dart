// Delete account (11): confirm, then the current password; `wrong_password`
// inline, `too_many_attempts`, `account_has_open_orders` with links to the
// orders, a single request on a double tap, and success back to the Store
// as a guest. No Stitch frame: the dialog is drawn in the ConfirmDialog
// style, with golden images of the open-orders state.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';
import 'package:jawroam_app/features/account/presentation/delete_account_dialog.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_account_repository.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_orders_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

void main() {
  late User user;
  late ApiException openOrders;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fixtures = MockFixtures();
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
    openOrders = await fixtures.apiException('account_has_open_orders');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(
    WidgetTester tester,
    FakeAccountRepository account, {
    MemorySessionStore? store,
  }) async {
    final app = await pumpTestApp(
      tester,
      store:
          store ??
          (MemorySessionStore()
            ..write(StoredSession(token: '7|abc', user: user))),
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            meAnswers: [
              for (var i = 0; i < 2; i++)
                Me(user: user, esims: EsimCounts.zero),
            ],
          ),
        ),
        ordersRepositoryProvider.overrideWithValue(FakeOrdersRepository()),
      ],
    );
    await app.go('/account');
    return app;
  }

  /// Taps "Delete account" and confirms, so the password dialog shows.
  Future<void> openPasswordDialog(WidgetTester tester) async {
    await tester.ensureVisible(find.text('حذف الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('بدك تحذف حسابك؟'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(find.byType(DeleteAccountDialog), findsOneWidget);
  }

  Future<void> submit(WidgetTester tester, String password) async {
    await tester.enterText(find.byType(EditableText), password);
    await tester.pump();
    await tester.tap(find.text('احذف حسابي'));
    await tester.pumpAndSettle();
  }

  testWidgets('cancelling the confirm sends nothing', (tester) async {
    final account = FakeAccountRepository();
    await open(tester, account);
    await tester.ensureVisible(find.text('حذف الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(find.byType(DeleteAccountDialog), findsNothing);
    expect(account.deletePasswords, isEmpty);
  });

  testWidgets('the button waits for a password', (tester) async {
    final account = FakeAccountRepository();
    await open(tester, account);
    await openPasswordDialog(tester);
    await tester.tap(find.text('احذف حسابي'));
    await tester.pumpAndSettle();
    expect(account.deletePasswords, isEmpty);
  });

  testWidgets('wrong_password shows on the field, and clears on typing', (
    tester,
  ) async {
    final account = FakeAccountRepository(
      deleteAnswers: [
        const ApiException(errorCode: 'wrong_password', statusCode: 403),
      ],
    );
    await open(tester, account);
    await openPasswordDialog(tester);
    await submit(tester, 'wrong-pass');
    expect(account.deletePasswords, ['wrong-pass']);
    expect(find.text('كلمة السر غلط'), findsOneWidget);
    expect(find.byType(DeleteAccountDialog), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'other');
    await tester.pump();
    expect(find.text('كلمة السر غلط'), findsNothing);
  });

  testWidgets('too_many_attempts shows the minutes left', (tester) async {
    final account = FakeAccountRepository(
      deleteAnswers: [
        const ApiException(
          errorCode: 'too_many_attempts',
          statusCode: 429,
          data: {'retry_after': 600},
        ),
      ],
    );
    await open(tester, account);
    await openPasswordDialog(tester);
    await submit(tester, 'secret');
    expect(find.text('حاولت كثير. جرّب كمان 10 دقايق'), findsOneWidget);
  });

  testWidgets('open orders: the server message and a link to each order', (
    tester,
  ) async {
    final account = FakeAccountRepository(deleteAnswers: [openOrders]);
    final app = await open(tester, account);
    await openPasswordDialog(tester);
    await submit(tester, 'secret');
    expect(find.text(openOrders.message!), findsOneWidget);
    expect(find.text('JW-20261214-0050'), findsOneWidget);
    expect(app.container.read(sessionProvider).isSignedIn, isTrue);

    await tester.tap(find.text('JW-20261214-0050'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DeleteAccountDialog), findsNothing);
    expect(app.router.state.uri.toString(), '/esims/1201');
  });

  testWidgets('a server error shows its message and allows a retry', (
    tester,
  ) async {
    final account = FakeAccountRepository(
      deleteAnswers: [
        const ApiException(errorCode: 'server_error', statusCode: 500),
        null,
      ],
    );
    final app = await open(tester, account);
    await openPasswordDialog(tester);
    await submit(tester, 'secret');
    expect(
      find.text('ما قدرنا نحذف حسابك هلأ، جرّب مرة ثانية بعد شوي'),
      findsOneWidget,
    );

    await tester.tap(find.text('احذف حسابي'));
    await tester.pumpAndSettle();
    expect(account.deletePasswords, ['secret', 'secret']);
    expect(app.container.read(sessionProvider), isA<SessionGuest>());
  });

  testWidgets('a double tap sends one request; success goes to the Store', (
    tester,
  ) async {
    final pending = Completer<void>();
    final store = MemorySessionStore()
      ..write(StoredSession(token: '7|abc', user: user));
    final account = FakeAccountRepository(deleteAnswers: [pending]);
    final app = await open(tester, account, store: store);
    await openPasswordDialog(tester);
    await tester.enterText(find.byType(EditableText), 'secret');
    await tester.pump();
    await tester.tap(find.text('احذف حسابي'));
    await tester.pump();
    expect(find.text('جاري الحذف...'), findsOneWidget);
    await tester.tap(find.text('جاري الحذف...'), warnIfMissed: false);
    await tester.pump();
    expect(account.deletePasswords, ['secret']);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(DeleteAccountDialog), findsNothing);
    expect(app.container.read(sessionProvider), isA<SessionGuest>());
    expect(await store.read(), isNull);
    expect(app.location, '/store');
    expect(find.text('انحذف حسابك'), findsOneWidget);
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('open orders, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        final account = FakeAccountRepository(deleteAnswers: [openOrders]);
        await open(tester, account);
        final ar = locale.languageCode == 'ar';
        final delete = find.text(ar ? 'حذف الحساب' : 'Delete account');
        await tester.ensureVisible(delete);
        await tester.pumpAndSettle();
        await tester.tap(delete);
        await tester.pumpAndSettle();
        await tester.tap(find.text(ar ? 'متابعة' : 'Continue'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), 'secret');
        await tester.pump();
        await tester.tap(find.text(ar ? 'احذف حسابي' : 'Delete my account'));
        await tester.pumpAndSettle();
        // The caret blinks; keyboard focus off keeps the image still.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            goldenFile('11_delete_account_open_orders', locale),
          ),
        );
      });
    }
  });
}
