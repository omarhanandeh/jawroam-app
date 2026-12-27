import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/network/interceptors/session_expiry_interceptor.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

Matcher _apiError(String code, {int? status}) => throwsA(
  isA<ApiException>()
      .having((e) => e.errorCode, 'errorCode', code)
      .having((e) => e.statusCode, 'statusCode', status ?? anything),
);

const _draft = RegistrationDraft(
  name: 'Lina Haddad',
  email: 'lina@example.com',
  phone: '+962795550101',
  password: 'secret-pass',
  acceptTerms: true,
);

RegistrationDraft _draftWith({String? phone, String? email}) =>
    RegistrationDraft(
      name: _draft.name,
      email: email ?? _draft.email,
      phone: phone ?? _draft.phone,
      password: _draft.password,
      acceptTerms: true,
    );

const _noEmailDraft = RegistrationDraft(
  name: 'Lina Haddad',
  phone: '+962795550101',
  password: 'secret-pass',
  acceptTerms: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MockAuthRepository', () {
    late DateTime now;
    String? signedIn;
    late MockAuthRepository repo;

    setUp(() {
      now = DateTime.utc(2026, 12, 16, 9);
      signedIn = null;
      repo = MockAuthRepository(
        MockFixtures(),
        signedInPhone: () => signedIn,
        now: () => now,
      );
    });

    test('localDigits accepts every phone form', () {
      for (final phone in [
        '+962791234567',
        '0791234567',
        '791234567',
        '00962791234567',
      ]) {
        expect(MockAuthRepository.localDigits(phone), '791234567');
      }
    });

    group('register', () {
      test('checks the form and returns the phone in E.164', () async {
        final check = await repo.register(_draftWith(phone: '0795550101'));
        expect(check.phone, '+962795550101');
        expect(check.whatsappAvailable, isTrue);
      });

      test('790000004 has no WhatsApp', () async {
        final check = await repo.register(_draftWith(phone: '790000004'));
        expect(check.whatsappAvailable, isFalse);
      });

      test('creates nothing: the same phone can register again', () async {
        await repo.register(_draft);
        await repo.register(_draft);
      });

      test('trigger inputs', () async {
        await expectLater(
          repo.register(_draftWith(phone: '790000000')),
          _apiError('phone_taken', status: 409),
        );
        await expectLater(
          repo.register(_draftWith(email: 'taken@example.com')),
          _apiError('email_taken', status: 409),
        );
        await expectLater(
          repo.register(_draftWith(email: 'ratelimit@example.com')),
          _apiError('too_many_requests', status: 429),
        );
        await expectLater(
          repo.register(_draftWith(phone: '123')),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'status', 422)
                .having((e) => e.fieldError('phone'), 'phone', isNotNull)
                .having((e) => e.fieldError('email'), 'email', isNull),
          ),
        );
      });
    });

    test('790000008 has no email', () async {
      final auth = await repo.login(phone: '790000008', password: 'secret');
      expect(auth.user.email, isNull);
      signedIn = '+962790000008';
      expect((await repo.me()).user.email, isNull);
      // Also after a restart, when the mock forgot its accounts.
      final fresh = MockAuthRepository(
        MockFixtures(),
        signedInPhone: () => signedIn,
      );
      expect((await fresh.me()).user.email, isNull);
    });

    group('sendOtp', () {
      Future<OtpSendResult> send([String phone = '795550101']) => repo.sendOtp(
        phone: phone,
        purpose: OtpPurpose.register,
        channel: OtpChannel.whatsapp,
      );

      test('returns the channel, cooldown and sends left', () async {
        final sent = await send();
        expect(sent.phone, '+962795550101');
        expect(sent.channel, OtpChannel.whatsapp);
        expect(sent.resendCooldown, 60);
        expect(sent.sendsRemaining, 3);
        expect(sent.blockedUntil, isNull);
      });

      test('falls back to SMS without WhatsApp', () async {
        expect((await send('790000004')).channel, OtpChannel.sms);
      });

      test('a resend inside the cooldown gives the seconds left', () async {
        await send();
        now = now.add(const Duration(seconds: 18));
        await expectLater(
          send(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'otp_cooldown')
                .having((e) => e.statusCode, 'status', 429)
                .having((e) => e.resendCooldown, 'cooldown', 42)
                .having((e) => e.blockedUntil, 'blocked', isNull),
          ),
        );
        // Another phone isn't affected.
        await send('795550102');
      });

      test('blocks for an hour after 4 sends, then starts again', () async {
        for (var i = 3; i >= 0; i--) {
          expect((await send()).sendsRemaining, i);
          now = now.add(const Duration(seconds: 61));
        }
        final blockedUntil = DateTime.utc(2026, 12, 16, 9, 3, 3);
        await expectLater(
          send(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'otp_blocked')
                .having((e) => e.resendCooldown, 'cooldown', isNull)
                .having(
                  (e) => e.blockedUntil,
                  'blocked',
                  blockedUntil.add(const Duration(hours: 1)),
                ),
          ),
        );
        now = now.add(const Duration(hours: 1));
        expect((await send()).sendsRemaining, 3);
      });

      test('trigger inputs', () async {
        await expectLater(
          send('790000000'),
          _apiError('phone_taken', status: 409),
        );
        await expectLater(
          send('790000001'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'otp_cooldown')
                .having((e) => e.resendCooldown, 'cooldown', 42),
          ),
        );
        await expectLater(
          send('790000002'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'otp_blocked')
                .having((e) => e.blockedUntil, 'blocked', isNotNull),
          ),
        );
        await expectLater(
          send('790000003'),
          _apiError('otp_send_failed', status: 503),
        );
      });

      test('reset: a taken phone is fine', () async {
        final sent = await repo.sendOtp(
          phone: '790000000',
          purpose: OtpPurpose.reset,
          channel: OtpChannel.sms,
        );
        expect(sent.channel, OtpChannel.sms);
      });
    });

    group('verifyOtp', () {
      Future<OtpVerification> verify(
        String code, {
        OtpPurpose purpose = OtpPurpose.register,
        RegistrationDraft? draft = _draft,
        String phone = '+962795550101',
      }) => repo.verifyOtp(
        phone: phone,
        code: code,
        purpose: purpose,
        draft: draft,
      );

      test('register creates the account from the draft', () async {
        final result = await verify('123456');
        expect(result, isA<OtpVerifiedRegister>());
        final auth = (result as OtpVerifiedRegister).auth;
        expect(auth.token, isNotEmpty);
        expect(auth.user.name, 'Lina Haddad');
        expect(auth.user.initials, 'LH');
        expect(auth.user.email, 'lina@example.com');
        expect(auth.user.phone, '+962795550101');
        expect(auth.user.phoneVerified, isTrue);

        // The account now exists, as on the server.
        await expectLater(repo.register(_draft), _apiError('phone_taken'));
        await expectLater(
          repo.sendOtp(
            phone: _draft.phone,
            purpose: OtpPurpose.register,
            channel: OtpChannel.sms,
          ),
          _apiError('phone_taken'),
        );
        await expectLater(verify('123456'), _apiError('phone_taken'));
      });

      test('register without an email creates an account with none', () async {
        await repo.register(_noEmailDraft);
        final result = await verify('123456', draft: _noEmailDraft);
        expect((result as OtpVerifiedRegister).auth.user.email, isNull);
        signedIn = _noEmailDraft.phone;
        expect((await repo.me()).user.email, isNull);
      });

      test('register without a draft is a mistake', () {
        expect(() => verify('123456', draft: null), throwsArgumentError);
      });

      test('reset returns a reset token and needs no draft', () async {
        final result = await verify(
          '123456',
          purpose: OtpPurpose.reset,
          draft: null,
        );
        expect(
          (result as OtpVerifiedReset).resetToken.token,
          'mock-reset-token-5f2c9a',
        );
      });

      test('trigger codes', () async {
        await expectLater(
          verify('000000'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'otp_invalid')
                .having((e) => e.attemptsRemaining, 'left', 3),
          ),
        );
        await expectLater(verify('111111'), _apiError('otp_expired'));
        await expectLater(
          verify('222222'),
          _apiError('otp_max_attempts', status: 429),
        );
        await expectLater(
          verify('333333'),
          _apiError('otp_not_found', status: 404),
        );
        await expectLater(
          verify('12345'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.fieldError('code'),
              'code',
              isNotNull,
            ),
          ),
        );
      });

      test('a taken email is checked before the code', () async {
        await expectLater(
          verify('000000', draft: _draftWith(email: 'taken@example.com')),
          _apiError('email_taken', status: 409),
        );
        await expectLater(
          verify('123456', phone: '790000000'),
          _apiError('phone_taken', status: 409),
        );
      });
    });

    group('login', () {
      test('returns a token and the user for that phone', () async {
        final result = await repo.login(
          phone: '0791112222',
          password: 'anything',
        );
        expect(result.token, isNotEmpty);
        expect(result.user.phone, '+962791112222');
      });

      test('a registered account logs in as itself', () async {
        await repo.verifyOtp(
          phone: _draft.phone,
          code: '123456',
          purpose: OtpPurpose.register,
          draft: _draft,
        );
        final result = await repo.login(
          phone: _draft.phone,
          password: _draft.password,
        );
        expect(result.user.name, 'Lina Haddad');
      });

      test('trigger inputs', () async {
        await expectLater(
          repo.login(phone: '791234567', password: 'wrong-pass'),
          _apiError('invalid_credentials', status: 401),
        );
        await expectLater(
          repo.login(phone: '791234567', password: 'locked-pass'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.errorCode, 'code', 'too_many_attempts')
                .having((e) => e.retryAfter, 'retry', 900),
          ),
        );
        await expectLater(
          repo.login(phone: '790000009', password: 'x'),
          _apiError('account_suspended', status: 403),
        );
      });
    });

    test('790000007 has no account until it signs up', () async {
      Future<Object?> reset() => repo.sendOtp(
        phone: '790000007',
        purpose: OtpPurpose.reset,
        channel: OtpChannel.sms,
      );
      Future<AuthResult> login() =>
          repo.login(phone: '0790000007', password: 'secret123');

      await expectLater(login(), _apiError('account_not_found', status: 404));
      await expectLater(reset(), _apiError('account_not_found', status: 404));

      await repo.verifyOtp(
        phone: '+962790000007',
        code: '123456',
        purpose: OtpPurpose.register,
        draft: _draft,
      );
      expect((await login()).user.phone, '+962790000007');
      expect(await reset(), isA<OtpSendResult>());
    });

    group('resetPassword', () {
      test('signs in', () async {
        final result = await repo.resetPassword(
          phone: '791112222',
          resetToken: 't',
          password: 'new-password',
        );
        expect(result.user.phone, '+962791112222');
        expect(result.token, isNotEmpty);
      });

      test('trigger inputs', () async {
        await expectLater(
          repo.resetPassword(
            phone: '790000005',
            resetToken: 't',
            password: 'new-password',
          ),
          _apiError('invalid_reset_token', status: 422),
        );
        await expectLater(
          repo.resetPassword(
            phone: '791112222',
            resetToken: 't',
            password: 'short',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.fieldError('password'),
              'password',
              isNotNull,
            ),
          ),
        );
      });
    });

    group('logout and me', () {
      test('need a session', () async {
        await expectLater(repo.me(), _apiError('unauthenticated', status: 401));
        await expectLater(repo.logout(), _apiError('unauthenticated'));
      });

      test('me returns the signed-in user and counts', () async {
        signedIn = '+962791112222';
        final me = await repo.me();
        expect(me.user.phone, '+962791112222');
        expect(me.esims.total, 11);
        expect(me.esims.awaitingPayment, 1);
        await repo.logout();
      });

      test('me returns an account created in the mock', () async {
        await repo.verifyOtp(
          phone: _draft.phone,
          code: '123456',
          purpose: OtpPurpose.register,
          draft: _draft,
        );
        signedIn = _draft.phone;
        expect((await repo.me()).user.name, 'Lina Haddad');
      });

      test('signed in as 790000009 is suspended', () async {
        signedIn = '+962790000009';
        await expectLater(
          repo.me(),
          _apiError('account_suspended', status: 403),
        );
        await expectLater(repo.logout(), _apiError('account_suspended'));
      });
    });
  });

  group('DioAuthRepository', () {
    late FakeAdapter adapter;
    late DioAuthRepository repo;
    final fixtures = MockFixtures();

    DioAuthRepository build({String? deviceName = 'iPhone15,2'}) =>
        DioAuthRepository(
          createApiDio(
            baseUrl: 'https://api.test/api/v1/mobile',
            clientInfo: testClient,
            languageCode: () => 'ar',
            token: () => '12|abc',
            onSignedOut: (_, _) {},
            onUpdateRequired: () {},
            adapter: adapter,
          ),
          deviceName: deviceName,
        );

    setUp(() {
      adapter = FakeAdapter();
      repo = build();
    });

    RequestOptions last() => adapter.requests.last;

    Map<String, dynamic> lastBody() {
      final data = last().data;
      return Map<String, dynamic>.from(
        data is String ? jsonDecode(data) as Map : data as Map,
      );
    }

    void expectPost(String path) {
      expect(last().method, 'POST');
      expect(last().uri.toString(), 'https://api.test/api/v1/mobile$path');
    }

    test('register sends the draft and parses the check', () async {
      adapter.reply(200, await fixtures.load('auth_register.json'));
      final check = await repo.register(_draft);
      expectPost('/auth/register');
      expect(lastBody(), _draft.toJson());
      expect(check.phone, '+962795550101');
      expect(check.whatsappAvailable, isTrue);
    });

    test('sendOtp sends phone, purpose and channel', () async {
      adapter.reply(200, await fixtures.load('auth_otp_send.json'));
      final sent = await repo.sendOtp(
        phone: '+962795550101',
        purpose: OtpPurpose.reset,
        channel: OtpChannel.whatsapp,
      );
      expectPost('/auth/otp/send');
      expect(lastBody(), {
        'phone': '+962795550101',
        'purpose': 'reset',
        'channel': 'whatsapp',
      });
      expect(sent.resendCooldown, 60);
    });

    test('sendOtp errors keep their timing data', () async {
      final cooldown = await fixtures.load('errors/otp_cooldown.json');
      adapter.reply(429, cooldown['body'] as Object);
      await expectLater(
        repo.sendOtp(
          phone: '+962795550101',
          purpose: OtpPurpose.register,
          channel: OtpChannel.sms,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'code', 'otp_cooldown')
              .having((e) => e.resendCooldown, 'cooldown', 42),
        ),
      );
    });

    test('verifyOtp for register sends every draft field', () async {
      adapter.reply(201, await fixtures.load('auth_otp_verify_register.json'));
      final result = await repo.verifyOtp(
        phone: '+962795550101',
        code: '123456',
        purpose: OtpPurpose.register,
        draft: _draftWith(phone: '0795550101'),
      );
      expectPost('/auth/otp/verify');
      expect(lastBody(), {
        'name': 'Lina Haddad',
        'email': 'lina@example.com',
        'phone': '+962795550101',
        'password': 'secret-pass',
        'password_confirmation': 'secret-pass',
        'accept_terms': true,
        'purpose': 'register',
        'code': '123456',
        'device_name': 'iPhone15,2',
      });
      expect((result as OtpVerifiedRegister).auth.user.id, 77);
    });

    test('without an email, register and verifyOtp send none', () async {
      adapter.reply(200, await fixtures.load('auth_register.json'));
      await repo.register(_noEmailDraft);
      expect(lastBody().containsKey('email'), isFalse);

      adapter.reply(201, await fixtures.load('auth_otp_verify_register.json'));
      await repo.verifyOtp(
        phone: '+962795550101',
        code: '123456',
        purpose: OtpPurpose.register,
        draft: _noEmailDraft,
      );
      expect(lastBody().containsKey('email'), isFalse);
    });

    test('verifyOtp for reset sends no draft field', () async {
      adapter.reply(200, await fixtures.load('auth_otp_verify_reset.json'));
      final result = await repo.verifyOtp(
        phone: '+962791234567',
        code: '123456',
        purpose: OtpPurpose.reset,
        draft: _draft,
      );
      expect(lastBody(), {
        'phone': '+962791234567',
        'purpose': 'reset',
        'code': '123456',
        'device_name': 'iPhone15,2',
      });
      expect((result as OtpVerifiedReset).resetToken.expiresIn, 900);
    });

    test('verifyOtp for register without a draft sends nothing', () {
      expect(
        () => repo.verifyOtp(
          phone: '+962795550101',
          code: '123456',
          purpose: OtpPurpose.register,
        ),
        throwsArgumentError,
      );
      expect(adapter.requests, isEmpty);
    });

    test('verifyOtp errors', () async {
      final invalid = await fixtures.load('errors/otp_invalid.json');
      adapter.reply(422, invalid['body'] as Object);
      await expectLater(
        repo.verifyOtp(
          phone: '+962791234567',
          code: '000000',
          purpose: OtpPurpose.reset,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'code', 'otp_invalid')
              .having((e) => e.attemptsRemaining, 'left', 3),
        ),
      );
    });

    test('login sends phone, password and device name', () async {
      adapter.reply(200, await fixtures.load('auth_login.json'));
      final result = await repo.login(
        phone: '+962791234567',
        password: 'pass1234',
      );
      expectPost('/auth/login');
      expect(lastBody(), {
        'phone': '+962791234567',
        'password': 'pass1234',
        'device_name': 'iPhone15,2',
      });
      expect(result.token, startsWith('12|'));
      expect(result.user.id, 42);
    });

    test('without a device name, device_name is left out', () async {
      repo = build(deviceName: null);
      adapter.reply(200, await fixtures.load('auth_login.json'));
      await repo.login(phone: '+962791234567', password: 'pass1234');
      expect(lastBody().containsKey('device_name'), isFalse);
    });

    test('login errors', () async {
      adapter.reply(401, errorBody('invalid_credentials'));
      await expectLater(
        repo.login(phone: '+962791234567', password: 'x'),
        _apiError('invalid_credentials', status: 401),
      );
      final locked = await fixtures.load('errors/too_many_attempts.json');
      adapter.reply(429, locked['body'] as Object);
      await expectLater(
        repo.login(phone: '+962791234567', password: 'x'),
        throwsA(isA<ApiException>().having((e) => e.retryAfter, 'retry', 900)),
      );
    });

    test('resetPassword sends the token and the password twice', () async {
      adapter.reply(200, await fixtures.load('auth_reset_password.json'));
      final result = await repo.resetPassword(
        phone: '+962791234567',
        resetToken: 'rt',
        password: 'new-password',
      );
      expectPost('/auth/reset-password');
      expect(lastBody(), {
        'phone': '+962791234567',
        'reset_token': 'rt',
        'password': 'new-password',
        'password_confirmation': 'new-password',
        'device_name': 'iPhone15,2',
      });
      expect(result.token, startsWith('14|'));
    });

    test('resetPassword errors', () async {
      adapter.reply(422, errorBody('invalid_reset_token'));
      await expectLater(
        repo.resetPassword(
          phone: '+962791234567',
          resetToken: 'rt',
          password: 'new-password',
        ),
        _apiError('invalid_reset_token', status: 422),
      );
    });

    test('logout posts with the token', () async {
      adapter.reply(200, await fixtures.load('empty_ok.json'));
      await repo.logout();
      expectPost('/auth/logout');
      expect(last().headers['Authorization'], 'Bearer 12|abc');
    });

    test('me parses the user and counts', () async {
      adapter.reply(200, await fixtures.load('auth_me.json'));
      final me = await repo.me();
      expect(last().method, 'GET');
      expect(last().uri.toString(), 'https://api.test/api/v1/mobile/auth/me');
      expect(me.user.id, 42);
      expect(me.esims.total, 11);
    });

    test('quiet me tells the session interceptor to stay out', () async {
      adapter.reply(200, await fixtures.load('auth_me.json'));
      await repo.me(quiet: true);
      expect(last().extra[SessionExpiryInterceptor.skipKey], isTrue);
      adapter.reply(200, await fixtures.load('auth_me.json'));
      await repo.me();
      expect(
        last().extra.containsKey(SessionExpiryInterceptor.skipKey),
        isFalse,
      );
    });

    test('me errors and bad bodies become ApiException', () async {
      adapter.reply(403, errorBody('account_suspended'));
      await expectLater(repo.me(), _apiError('account_suspended'));
      adapter.reply(200, {'status': true, 'message': 'OK', 'data': {}});
      await expectLater(repo.me(), _apiError(ApiErrorCode.serverError));
      adapter.fail(DioExceptionType.connectionError);
      await expectLater(repo.me(), _apiError(ApiErrorCode.networkError));
    });
  });

  test('the provider picks the implementation from the API mode', () {
    final mockContainer = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(ApiMode.mock)],
    );
    addTearDown(mockContainer.dispose);
    expect(
      mockContainer.read(authRepositoryProvider),
      isA<MockAuthRepository>(),
    );

    final realContainer = ProviderContainer(
      overrides: [
        apiModeProvider.overrideWithValue(ApiMode.real),
        dioProvider.overrideWithValue(Dio()),
        clientInfoProvider.overrideWithValue(testClient),
      ],
    );
    addTearDown(realContainer.dispose);
    expect(
      realContainer.read(authRepositoryProvider),
      isA<DioAuthRepository>(),
    );
  });
}
