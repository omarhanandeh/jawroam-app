import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';
import 'package:jawroam_app/features/auth/presentation/otp_method_sheet.dart';
import 'package:jawroam_app/features/auth/presentation/otp_send_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_controller.dart';
import 'package:jawroam_app/features/auth/presentation/register_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

/// Answers `sendOtp` from [answers] in order: an [OtpSendResult], or an
/// error to throw. Records the channels it was asked for.
class _SendFake extends FakeAuthRepository {
  _SendFake(this.answers);

  final List<Object> answers;
  final List<(String, OtpPurpose, OtpChannel)> sends = [];

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) async {
    sends.add((phone, purpose, channel));
    final next = answers.removeAt(0);
    if (next is OtpSendResult) return next;
    throw next;
  }
}

OtpSendResult _sent(OtpChannel channel) => OtpSendResult(
  phone: '+962791234567',
  channel: channel,
  expiresIn: 300,
  resendCooldown: 60,
  sendsRemaining: 3,
);

ApiException _error(String code, {int status = 429, Object? data}) =>
    ApiException(
      errorCode: code,
      statusCode: status,
      message: 'server says $code',
      data: data as Map<String, dynamic>?,
    );

const _signUp = OtpSendRequest(
  phone: '+962791234567',
  purpose: OtpPurpose.register,
  offerWhatsapp: true,
);

Finder get _sendButton => find.widgetWithText(AppButton, 'أرسل الرمز');

AppButton _button(WidgetTester tester) => tester.widget<AppButton>(_sendButton);

SelectableOptionCard _card(WidgetTester tester, OtpChannel channel) =>
    tester.widget(find.byKey(ValueKey('otpChannel-${channel.wire}')));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('OtpSendRequest', () {
    test('sign-up offers WhatsApp only when register said so', () {
      SignUpDraft draft(bool whatsapp) => SignUpDraft(
        draft: const RegistrationDraft(
          name: 'Omar',
          email: 'omar@example.com',
          phone: '+962791234567',
          password: 'secret123',
          acceptTerms: true,
        ),
        check: RegisterCheck(
          phone: '+962791234567',
          whatsappAvailable: whatsapp,
        ),
      );
      expect(OtpSendRequest.signUp(draft(true)).channels, [
        OtpChannel.whatsapp,
        OtpChannel.sms,
      ]);
      expect(OtpSendRequest.signUp(draft(false)).channels, [OtpChannel.sms]);
    });

    test('forgot password always offers both', () {
      final request = OtpSendRequest.reset('+962791234567');
      expect(request.purpose, OtpPurpose.reset);
      expect(request.channels, [OtpChannel.whatsapp, OtpChannel.sms]);
    });
  });

  group('OtpSendController.limitFor', () {
    final now = DateTime.utc(2026, 12, 16, 10);

    test('otp_cooldown counts down from resend_cooldown', () {
      final limit = OtpSendController.limitFor(
        _error(AuthErrorCode.otpCooldown, data: {'resend_cooldown': 42}),
        now,
      )!;
      expect(limit.kind, OtpLimitKind.cooldown);
      expect(limit.secondsLeft(now), 42);
      expect(limit.minutesLeft(now), 1);
      expect(limit.secondsLeft(now.add(const Duration(seconds: 42))), 0);
    });

    test('otp_blocked ends at blocked_until', () {
      final limit = OtpSendController.limitFor(
        _error(
          AuthErrorCode.otpBlocked,
          data: {'blocked_until': '2026-12-16T10:04:10+00:00'},
        ),
        now,
      )!;
      expect(limit.kind, OtpLimitKind.blocked);
      expect(limit.minutesLeft(now), 5);
    });

    test('missing timings fall back to the server rules', () {
      expect(
        OtpSendController.limitFor(
          _error(AuthErrorCode.otpCooldown),
          now,
        )!.secondsLeft(now),
        60,
      );
      expect(
        OtpSendController.limitFor(
          _error(AuthErrorCode.otpBlocked),
          now,
        )!.minutesLeft(now),
        60,
      );
    });

    test('other errors are no limit', () {
      expect(
        OtpSendController.limitFor(
          _error(AuthErrorCode.otpSendFailed, status: 503),
          now,
        ),
        isNull,
      );
    });
  });

  group('sheet', () {
    late DateTime clock;

    /// Opens the sheet for [request] from a button; the outcome it pops is
    /// stored in the returned list.
    Future<(ProviderContainer, List<OtpSendOutcome?>)> openSheet(
      WidgetTester tester,
      AuthRepository repository, {
      OtpSendRequest request = _signUp,
      Locale locale = const Locale('ar'),
    }) async {
      useGoldenPhone(tester);
      clock = DateTime.utc(2026, 12, 16, 10);
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(repository),
          otpClockProvider.overrideWithValue(() => clock),
        ],
      );
      addTearDown(container.dispose);
      final outcomes = <OtpSendOutcome?>[];
      await tester.pumpWidget(
        goldenApp(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async =>
                      outcomes.add(await showOtpMethodSheet(context, request)),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
          locale: locale,
          wrap: (app) =>
              UncontrolledProviderScope(container: container, child: app),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return (container, outcomes);
    }

    testWidgets('shows the Stitch 10.1.1 sheet', (tester) async {
      await openSheet(tester, _SendFake([]));
      expect(find.text('كيف بدك يوصلك رمز التحقق؟'), findsOneWidget);
      expect(find.text('+962 79 123 4567'), findsOneWidget);
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.text('واتساب'), findsOneWidget);
      expect(find.text('مُستحسن'), findsOneWidget);
      expect(find.text('بيوصلك حتى لو كنت برا الأردن'), findsOneWidget);
      expect(find.text('رسالة نصية SMS'), findsOneWidget);
      expect(find.text('بتوصلك على رقمك مباشرة'), findsOneWidget);
      expect(_card(tester, OtpChannel.whatsapp).selected, isTrue);
      expect(_card(tester, OtpChannel.sms).selected, isFalse);
      expect(_button(tester).onPressed, isNotNull);
    });

    testWidgets('the phone chip stays LTR in English too', (tester) async {
      await openSheet(tester, _SendFake([]), locale: const Locale('en'));
      expect(find.text('How do you want to get your code?'), findsOneWidget);
      final chip = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('otpPhoneChip')),
          matching: find.byType(Text),
        ),
      );
      expect(chip.textDirection, TextDirection.ltr);
      expect(find.text('Recommended'), findsOneWidget);
    });

    testWidgets('hides WhatsApp when register said it is unavailable', (
      tester,
    ) async {
      await openSheet(
        tester,
        _SendFake([]),
        request: const OtpSendRequest(
          phone: '+962791234567',
          purpose: OtpPurpose.register,
          offerWhatsapp: false,
        ),
      );
      expect(find.text('واتساب'), findsNothing);
      expect(find.text('مُستحسن'), findsNothing);
      expect(_card(tester, OtpChannel.sms).selected, isTrue);
    });

    testWidgets('forgot password shows both channels', (tester) async {
      await openSheet(
        tester,
        _SendFake([]),
        request: OtpSendRequest.reset('+962791234567'),
      );
      expect(find.text('واتساب'), findsOneWidget);
      expect(find.text('رسالة نصية SMS'), findsOneWidget);
      expect(_card(tester, OtpChannel.whatsapp).selected, isTrue);
    });

    testWidgets('sends the chosen channel and keeps the challenge', (
      tester,
    ) async {
      final repository = _SendFake([_sent(OtpChannel.sms)]);
      final (container, outcomes) = await openSheet(tester, repository);

      await tester.tap(find.text('رسالة نصية SMS'));
      await tester.pump();
      expect(_card(tester, OtpChannel.sms).selected, isTrue);

      await tester.tap(_sendButton);
      await tester.pumpAndSettle();

      expect(repository.sends, [
        ('+962791234567', OtpPurpose.register, OtpChannel.sms),
      ]);
      expect(find.byType(OtpMethodSheet), findsNothing);
      final sent = outcomes.single as OtpSent;
      expect(sent.challenge.channel, OtpChannel.sms);
      expect(sent.challenge.result.resendCooldown, 60);
      expect(sent.challenge.sentAt, clock);
      expect(container.read(otpChallengeProvider), sent.challenge);
    });

    testWidgets('a server fallback to SMS is kept in the challenge', (
      tester,
    ) async {
      final (container, outcomes) = await openSheet(
        tester,
        _SendFake([_sent(OtpChannel.sms)]),
      );
      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      final challenge = (outcomes.single as OtpSent).challenge;
      expect(challenge.requestedChannel, OtpChannel.whatsapp);
      expect(challenge.fellBackToSms, isTrue);
    });

    testWidgets('otp_cooldown shows the 10.1.1b banner, then lets go', (
      tester,
    ) async {
      final repository = _SendFake([
        _error(AuthErrorCode.otpCooldown, data: {'resend_cooldown': 3}),
        _sent(OtpChannel.whatsapp),
      ]);
      final (_, outcomes) = await openSheet(tester, repository);

      await tester.tap(_sendButton);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('otpLimitBanner')), findsOneWidget);
      expect(
        find.text('استنى شوي، بتقدر تطلب رمز جديد بعد 3 ثواني'),
        findsOneWidget,
      );
      expect(_button(tester).onPressed, isNull);
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      expect(outcomes, isEmpty);

      clock = clock.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('استنى شوي، بتقدر تطلب رمز جديد بعد ثانيتين'),
        findsOneWidget,
      );

      clock = clock.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('otpLimitBanner')), findsNothing);
      expect(_button(tester).onPressed, isNotNull);

      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(outcomes.single, isA<OtpSent>());
    });

    testWidgets('otp_blocked shows the minutes left from blocked_until', (
      tester,
    ) async {
      await openSheet(
        tester,
        _SendFake([
          _error(
            AuthErrorCode.otpBlocked,
            data: {'blocked_until': '2026-12-16T10:05:00+00:00'},
          ),
        ]),
      );
      await tester.tap(_sendButton);
      await tester.pump();
      await tester.pump();
      expect(find.text('طلبت رموز كثير، جرّب بعد 5 دقايق'), findsOneWidget);
      expect(_button(tester).onPressed, isNull);
      // Picking a channel doesn't lift the limit.
      await tester.tap(find.text('رسالة نصية SMS'));
      await tester.pump();
      expect(_card(tester, OtpChannel.sms).selected, isTrue);
      expect(_button(tester).onPressed, isNull);
    });

    testWidgets('otp_send_failed shows an error and allows a retry', (
      tester,
    ) async {
      final repository = _SendFake([
        _error(AuthErrorCode.otpSendFailed, status: 503),
        _sent(OtpChannel.whatsapp),
      ]);
      final (_, outcomes) = await openSheet(tester, repository);
      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(find.text('ما قدرنا نبعتلك الرمز، جرّب كمان مرة'), findsOneWidget);
      expect(_button(tester).onPressed, isNotNull);

      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(outcomes.single, isA<OtpSent>());
      expect(repository.sends, hasLength(2));
    });

    testWidgets('an unknown error shows the server message', (tester) async {
      await openSheet(tester, _SendFake([_error('server_error', status: 500)]));
      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(find.text('server says server_error'), findsOneWidget);
    });

    testWidgets('a double tap sends once', (tester) async {
      final repository = _SendFake([_sent(OtpChannel.whatsapp)]);
      await openSheet(tester, repository);
      await tester.tap(_sendButton);
      await tester.tap(_sendButton, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repository.sends, hasLength(1));
    });

    testWidgets('Edit closes the sheet without sending', (tester) async {
      final repository = _SendFake([]);
      final (_, outcomes) = await openSheet(tester, repository);
      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(outcomes.single, isA<OtpEditPhone>());
      expect(repository.sends, isEmpty);
    });

    testWidgets('phone_taken on sign-up closes with the error', (tester) async {
      final (_, outcomes) = await openSheet(
        tester,
        _SendFake([_error(AuthErrorCode.phoneTaken, status: 409)]),
      );
      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(
        (outcomes.single as OtpPhoneTaken).error.errorCode,
        AuthErrorCode.phoneTaken,
      );
    });
  });

  test(
    'account_not_found: an outcome for reset, a failure for sign-up',
    () async {
      for (final purpose in OtpPurpose.values) {
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _SendFake([_error(AuthErrorCode.accountNotFound, status: 404)]),
            ),
          ],
        );
        addTearDown(container.dispose);
        final provider = otpSendControllerProvider(
          OtpSendRequest(
            phone: '+962791234567',
            purpose: purpose,
            offerWhatsapp: true,
          ),
        );
        container.listen(provider, (_, _) {});
        final outcome = await container.read(provider.notifier).send();
        final reset = purpose == OtpPurpose.reset;
        expect(outcome, reset ? isA<OtpAccountNotFound>() : isA<OtpNotSent>());
        expect(container.read(provider).failure, reset ? isNull : isNotNull);
        expect(container.read(otpChallengeProvider), isNull);
      }
    },
  );

  group('sign-up flow (mock API)', () {
    Future<TestApp> submitForm(WidgetTester tester, String phone) async {
      useGoldenPhone(tester);
      final app = await pumpTestApp(tester);
      await app.go('/auth/register?from=%2Fesims');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Omar Ali');
      await tester.enterText(fields.at(1), 'omar@example.com');
      await tester.enterText(fields.at(2), phone);
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final submit = find.widgetWithText(AppButton, 'إنشاء حساب');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('register opens the sheet, and sending opens 10.1.2', (
      tester,
    ) async {
      final app = await submitForm(tester, '0791234567');
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      expect(find.text('+962 79 123 4567'), findsOneWidget);

      await tester.tap(_sendButton);
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(
        app.router.state.uri.toString(),
        '/auth/verify?purpose=register&from=%2Fesims',
      );
      final challenge = app.container.read(otpChallengeProvider)!;
      expect(challenge.purpose, OtpPurpose.register);
      expect(challenge.phone, '+962791234567');
      expect(challenge.channel, OtpChannel.whatsapp);
      // The draft is still there for 10.1.2.
      expect(app.container.read(registrationDraftProvider), isNotNull);
    });

    testWidgets('a number without WhatsApp gets the SMS option only', (
      tester,
    ) async {
      await submitForm(tester, '790000004');
      expect(find.byType(OtpMethodSheet), findsOneWidget);
      expect(find.text('واتساب'), findsNothing);
      expect(_card(tester, OtpChannel.sms).selected, isTrue);
    });

    testWidgets('Edit goes back to the filled form', (tester) async {
      final app = await submitForm(tester, '0791234567');
      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(app.location, '/auth/register?from=%2Fesims');
      expect(find.text('79 123 4567'), findsOneWidget);
    });

    testWidgets('Edit focuses the phone field with its text selected', (
      tester,
    ) async {
      await submitForm(tester, '0791234567');
      // A closed sheet (no Edit) leaves the focus alone.
      final phone = find.byType(TextField).at(2);
      expect(tester.widget<TextField>(phone).focusNode!.hasFocus, isFalse);

      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(phone);
      expect(field.focusNode!.hasFocus, isTrue);
      final value = field.controller!.value;
      expect(value.text, '79 123 4567');
      expect(
        value.selection,
        const TextSelection(baseOffset: 0, extentOffset: 11),
      );
    });

    testWidgets('closing the sheet does not focus the phone field', (
      tester,
    ) async {
      await submitForm(tester, '0791234567');
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpMethodSheet), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField).at(2));
      expect(field.focusNode!.hasFocus, isFalse);
    });

    testWidgets('a blocked number shows the banner over the form', (
      tester,
    ) async {
      await submitForm(tester, '790000002');
      await tester.tap(_sendButton);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('otpLimitBanner')), findsOneWidget);
      expect(_button(tester).onPressed, isNull);
    });
  });

  testWidgets('openVerifyOtp tells the user about an SMS fallback', (
    tester,
  ) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester);
    await app.go('/auth/forgot');
    final context = tester.element(find.byType(Scaffold).last);
    final challenge = OtpChallenge(
      purpose: OtpPurpose.reset,
      phone: '+962790000004',
      requestedChannel: OtpChannel.whatsapp,
      result: _sent(OtpChannel.sms),
      sentAt: DateTime.utc(2026),
    );
    // As the sheet leaves it, so 10.1.2 has its code.
    app.container.read(otpChallengeProvider.notifier).set(challenge);
    openVerifyOtp(context, challenge);
    await tester.pumpAndSettle();
    expect(
      find.text('واتساب مش متاح لهالرقم، بعتنالك الرمز SMS'),
      findsOneWidget,
    );
    expect(app.router.state.uri.toString(), '/auth/verify?purpose=reset');
  });
}
