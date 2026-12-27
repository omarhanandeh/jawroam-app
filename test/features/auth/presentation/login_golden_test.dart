// Golden images of Login (10) in Arabic and English at 390×844: the default
// state, after a wrong password (the inline error), and for a number with
// no account (the notice with "Create account"). Compared with the
// Stitch frame `ba2b64c6` "تسجيل الدخول - الحالة الافتراضية".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

/// The server's `account_not_found` (its own texts: the mock's are Arabic
/// only).
class _NoAccount extends FakeAuthRepository {
  _NoAccount(this.locale);

  final Locale locale;

  ApiException get _error => ApiException(
    errorCode: AuthErrorCode.accountNotFound,
    statusCode: 404,
    message: locale.languageCode == 'ar'
        ? 'ما لقينا حساب بهالرقم. تأكد من الرقم أو اعمل حساب جديد.'
        : 'We couldn’t find an account with this number. Check the number '
              'or create an account.',
  );

  @override
  Future<AuthResult> login({
    required String phone,
    required String password,
  }) async => throw _error;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });

  Future<void> open(
    WidgetTester tester,
    Locale locale, {
    AuthRepository? repository,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      overrides: [
        if (repository != null)
          authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await app.go('/auth/login?from=%2Fesims');
    await pumpUntilPainted(tester);
  }

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;

    testWidgets('10 login, $lang', (tester) async {
      await open(tester, locale);
      await expectLater(
        find.byType(LoginPage),
        matchesGoldenFile(goldenFile('10_login', locale)),
      );
    });

    testWidgets('10 login, wrong password, $lang', (tester) async {
      await open(tester, locale);
      await tester.enterText(find.byType(TextField).at(0), '0791234567');
      await tester.enterText(find.byType(TextField).at(1), 'wrong-pass');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LoginPage),
        matchesGoldenFile(goldenFile('10_login_invalid', locale)),
      );
    });

    testWidgets('10 login, no account, $lang', (tester) async {
      await open(tester, locale, repository: _NoAccount(locale));
      await tester.enterText(find.byType(TextField).at(0), '0791234567');
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LoginPage),
        matchesGoldenFile(goldenFile('10_login_no_account', locale)),
      );
    });
  }
}
