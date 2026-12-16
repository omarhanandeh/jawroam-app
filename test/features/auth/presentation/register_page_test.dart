import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/auth/presentation/register_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

Finder _field(int i) => find.byType(TextField).at(i);
Finder get _name => _field(0);
Finder get _email => _field(1);
Finder get _phone => _field(2);
Finder get _password => _field(3);
Finder get _confirm => _field(4);
Finder get _submitButton => find.widgetWithText(AppButton, 'إنشاء حساب');

AppButton _button(WidgetTester tester) =>
    tester.widget<AppButton>(_submitButton);

/// Answers `register` from [answers] in order: a [RegisterCheck], or an
/// error to throw. Records the drafts it got.
class _RegisterFake extends FakeAuthRepository {
  _RegisterFake(this.answers);

  final List<Object> answers;
  final List<RegistrationDraft> drafts = [];

  @override
  Future<RegisterCheck> register(RegistrationDraft draft) async {
    drafts.add(draft);
    final next = answers.removeAt(0);
    if (next is RegisterCheck) return next;
    throw next;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(WidgetTester tester, {String? from = '/esims'}) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, store: MemorySessionStore());
    await app.go('/auth/login${from == null ? '' : '?from=%2Fesims'}');
    app.router.push('/auth/register${from == null ? '' : '?from=%2Fesims'}');
    await tester.pumpAndSettle();
    return app;
  }

  /// Pumps the page alone with [repository], so `onChecked` can be set.
  Future<ProviderContainer> openAlone(
    WidgetTester tester,
    AuthRepository repository, {
    SignUpChecked? onChecked,
  }) async {
    useGoldenPhone(tester);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      goldenApp(
        RegisterPage(onChecked: onChecked),
        locale: const Locale('ar'),
        wrap: (app) =>
            UncontrolledProviderScope(container: container, child: app),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> fill(
    WidgetTester tester, {
    String name = 'Omar Ali',
    String email = 'omar@example.com',
    String phone = '0791234567',
    String password = 'secret123',
    String? confirm,
    bool terms = true,
  }) async {
    await tester.enterText(_name, name);
    await tester.enterText(_email, email);
    await tester.enterText(_phone, phone);
    await tester.enterText(_password, password);
    await tester.enterText(_confirm, confirm ?? password);
    if (terms) {
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
    }
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(_submitButton);
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Stitch 10.1 form', (tester) async {
    await open(tester);
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.text('أنشئ حسابك'), findsOneWidget);
    expect(find.text('خطوة وحدة وبتكون جاهز لرحلتك الجاية'), findsOneWidget);
    expect(find.text('الاسم الكامل'), findsOneWidget);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.text('رقم الهاتف'), findsOneWidget);
    expect(find.text('على هالرقم بتوصلك الشريحة عبر واتساب'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);
    expect(find.text('تأكيد كلمة المرور'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);
    expect(find.text('سجّل دخولك'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
  });

  testWidgets('the button waits for a valid form, including the terms', (
    tester,
  ) async {
    await open(tester);
    expect(_button(tester).onPressed, isNull);

    await fill(tester, terms: false);
    expect(_button(tester).onPressed, isNull, reason: 'terms not accepted');

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(_button(tester).onPressed, isNotNull);

    for (final (finder, bad, reason) in [
      (_name, 'O', 'name too short'),
      (_email, 'omar@example', 'email invalid'),
      (_phone, '79123', 'phone incomplete'),
      (_password, 'secretabc', 'no number'),
      (_confirm, 'secret124', "passwords don't match"),
    ]) {
      final good = tester.widget<TextField>(finder).controller!.text;
      await tester.enterText(finder, bad);
      await tester.pump();
      expect(_button(tester).onPressed, isNull, reason: reason);
      await tester.enterText(finder, good);
      await tester.pump();
      expect(_button(tester).onPressed, isNotNull, reason: 'fixed: $reason');
    }
  });

  testWidgets('tapping the label toggles the terms box', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tapOnText(find.textRange.ofSubstring('بوافق على'));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('live match hint under the confirm field', (tester) async {
    await open(tester);
    await tester.enterText(_password, 'secret123');
    await tester.enterText(_confirm, 'secret12');
    await tester.pump();
    expect(find.text('كلمتين المرور مش متطابقات'), findsOneWidget);
    await tester.enterText(_confirm, 'secret123');
    await tester.pump();
    expect(find.text('كلمتين المرور متطابقات'), findsOneWidget);
  });

  testWidgets('success keeps the draft in memory and creates nothing', (
    tester,
  ) async {
    final app = await open(tester);
    await fill(tester, name: '  Omar Ali ', email: ' omar@example.com ');
    await submit(tester);

    final kept = app.container.read(registrationDraftProvider);
    expect(kept, isNotNull);
    expect(kept!.phone, '+962791234567');
    expect(kept.whatsappAvailable, isTrue);
    expect(kept.draft.name, 'Omar Ali');
    expect(kept.draft.email, 'omar@example.com');
    expect(kept.draft.password, 'secret123');
    expect(kept.draft.acceptTerms, isTrue);
    expect(app.router.state.uri.path, '/auth/register');
  });

  testWidgets('success calls onChecked with the draft', (tester) async {
    final fake = _RegisterFake([
      const RegisterCheck(phone: '+962791234567', whatsappAvailable: false),
    ]);
    SignUpDraft? checked;
    final container = await openAlone(
      tester,
      fake,
      onChecked: (_, draft) {
        checked = draft;
        return null;
      },
    );
    await fill(tester, phone: '+962 79 123 4567');
    await submit(tester);

    expect(fake.drafts.single.phone, '+962791234567');
    expect(fake.drafts.single.acceptTerms, isTrue);
    expect(checked, isNotNull);
    expect(checked!.whatsappAvailable, isFalse);
    expect(container.read(registrationDraftProvider), checked);
  });

  testWidgets('phone_taken and email_taken show on their fields', (
    tester,
  ) async {
    await open(tester);
    await fill(tester, phone: '790000000');
    await submit(tester);
    expect(
      find.text('هالرقم مسجّل عندنا. سجّل دخولك أو استرجع كلمة المرور.'),
      findsOneWidget,
    );

    // Editing the phone clears it.
    await tester.enterText(_phone, '791234567');
    await tester.pump();
    expect(find.textContaining('هالرقم مسجّل'), findsNothing);

    await tester.enterText(_email, 'taken@example.com');
    await tester.pump();
    await submit(tester);
    expect(find.text('هالإيميل مستخدم بحساب ثاني'), findsOneWidget);
  });

  testWidgets('422 errors show on their fields', (tester) async {
    final fake = _RegisterFake([
      const ApiException(
        errorCode: ApiErrorCode.validationFailed,
        statusCode: 422,
        message: 'الحقول مش صحيحة',
        errors: {
          'name': ['الاسم قصير'],
          'email': ['الإيميل مش صحيح'],
          'password_confirmation': ['التأكيد مش مطابق'],
          'accept_terms': ['لازم توافق على الشروط.'],
        },
      ),
    ]);
    await openAlone(tester, fake);
    await fill(tester);
    await submit(tester);
    expect(find.text('الاسم قصير'), findsOneWidget);
    expect(find.text('الإيميل مش صحيح'), findsOneWidget);
    expect(find.text('التأكيد مش مطابق'), findsOneWidget);
    expect(find.text('لازم توافق على الشروط.'), findsOneWidget);
  });

  testWidgets('other failures show a notice; offline has its own text', (
    tester,
  ) async {
    final fake = _RegisterFake([
      const ApiException(
        errorCode: ApiErrorCode.tooManyRequests,
        statusCode: 429,
        message: 'محاولات كثيرة. استنى شوي وجرّب مرة ثانية.',
      ),
      const ApiException(errorCode: ApiErrorCode.networkError),
    ]);
    await openAlone(tester, fake);
    await fill(tester);
    await submit(tester);
    expect(
      find.text('محاولات كثيرة. استنى شوي وجرّب مرة ثانية.'),
      findsOneWidget,
    );
    await submit(tester);
    expect(
      find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
      findsOneWidget,
    );
  });

  testWidgets('a field error passed in from outside keeps the form', (
    tester,
  ) async {
    final app = await open(tester);
    await fill(tester);
    await submit(tester);

    // What 10.1.2 does on `email_taken` from otp/verify (T-2.9).
    app.container
        .read(registerControllerProvider.notifier)
        .showError(
          const ApiException(
            errorCode: AuthErrorCode.emailTaken,
            statusCode: 409,
          ),
        );
    await tester.pump();
    expect(find.text('هالإيميل مستخدم بحساب ثاني'), findsOneWidget);
    expect(find.text('Omar Ali'), findsOneWidget);
    expect(find.text('79 123 4567'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('the draft is cleared when the user leaves sign-up', (
    tester,
  ) async {
    final app = await open(tester);
    await fill(tester);
    await submit(tester);
    expect(app.container.read(registrationDraftProvider), isNotNull);

    // Close the OTP method sheet (T-2.8) that the check opened.
    await tester.tap(find.text('تعديل'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('سجّل دخولك'));
    await tester.tap(find.text('سجّل دخولك'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(app.container.read(registrationDraftProvider), isNull);
  });

  testWidgets('"log in" opens login when there is nothing to pop', (
    tester,
  ) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester);
    await app.go('/auth/register?from=%2Fesims');
    await tester.ensureVisible(find.text('سجّل دخولك'));
    await tester.tap(find.text('سجّل دخولك'));
    await tester.pumpAndSettle();
    expect(app.location, '/auth/login?from=%2Fesims');
  });

  group('RegisterController.stateFor', () {
    test('taken codes go to their fields', () {
      expect(
        RegisterController.stateFor(
          const ApiException(errorCode: AuthErrorCode.phoneTaken),
        ).errorFor(RegisterField.phone),
        const RegisterFieldError.taken(),
      );
      expect(
        RegisterController.stateFor(
          const ApiException(errorCode: AuthErrorCode.emailTaken),
        ).errorFor(RegisterField.email),
        const RegisterFieldError.taken(),
      );
    });

    test('a 422 for no known field becomes a notice', () {
      const e = ApiException(
        errorCode: ApiErrorCode.validationFailed,
        errors: {
          'country_code': ['bad'],
        },
      );
      final state = RegisterController.stateFor(e);
      expect(state.fieldErrors, isEmpty);
      expect(state.failure, same(e));
    });
  });

  group('RegisterRules', () {
    test('name is 2–100 characters once trimmed', () {
      expect(RegisterRules.isValidName(' O '), isFalse);
      expect(RegisterRules.isValidName('عمر'), isTrue);
      expect(RegisterRules.isValidName('a' * 100), isTrue);
      expect(RegisterRules.isValidName('a' * 101), isFalse);
    });

    test('email', () {
      expect(RegisterRules.isValidEmail(' omar@example.com '), isTrue);
      expect(RegisterRules.isValidEmail('omar@example'), isFalse);
      expect(RegisterRules.isValidEmail('omar example.com'), isFalse);
      expect(
        RegisterRules.isValidEmail('${'a' * 250}@b.com'),
        isFalse,
        reason: 'over 255',
      );
    });
  });
}
