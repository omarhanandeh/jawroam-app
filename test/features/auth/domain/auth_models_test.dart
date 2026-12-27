import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixtures = MockFixtures();

  Future<T> parse<T>(String name, T Function(Map<String, dynamic>) fromJson) =>
      fixtures.load(name).then((body) => fromJson(body['data']));

  group('fixtures parse', () {
    test('auth_register.json', () async {
      final check = await parse('auth_register.json', RegisterCheck.fromJson);
      expect(check.phone, '+962795550101');
      expect(check.whatsappAvailable, isTrue);
    });

    test('auth_otp_send.json', () async {
      final sent = await parse('auth_otp_send.json', OtpSendResult.fromJson);
      expect(sent.phone, '+962795550101');
      expect(sent.channel, OtpChannel.whatsapp);
      expect(sent.expiresIn, 300);
      expect(sent.resendCooldown, 60);
      expect(sent.sendsRemaining, 3);
      expect(sent.blockedUntil, isNull);
    });

    test('auth_otp_verify_register.json', () async {
      final result = await parse(
        'auth_otp_verify_register.json',
        AuthResult.fromJson,
      );
      expect(result.token, startsWith('13|'));
      expect(result.user.id, 77);
      expect(result.user.phoneVerified, isTrue);
    });

    test('auth_otp_verify_reset.json', () async {
      final reset = await parse(
        'auth_otp_verify_reset.json',
        ResetToken.fromJson,
      );
      expect(reset.token, 'mock-reset-token-5f2c9a');
      expect(reset.expiresIn, 900);
    });

    test('auth_login.json', () async {
      final result = await parse('auth_login.json', AuthResult.fromJson);
      expect(result.token, startsWith('12|'));
      expect(result.user.phone, '+962791234567');
    });

    test('auth_reset_password.json', () async {
      final result = await parse(
        'auth_reset_password.json',
        AuthResult.fromJson,
      );
      expect(result.token, startsWith('14|'));
      expect(result.user.id, 42);
    });

    test('auth_me.json', () async {
      final me = await parse('auth_me.json', Me.fromJson);
      expect(me.user.id, 42);
      expect(me.esims, const EsimCounts(total: 11, awaitingPayment: 1));
    });

    test('through the envelope, as a repository reads them', () async {
      final result = await fixtures.data(
        'auth_login.json',
        AuthResult.fromJson,
      );
      expect(result.user.name, 'Omar Ali');
    });
  });

  group('OTP timing on errors', () {
    test('otp_cooldown carries resend_cooldown', () async {
      final e = await fixtures.apiException(AuthErrorCode.otpCooldown);
      expect(e.statusCode, 429);
      expect(e.errorCode, AuthErrorCode.otpCooldown);
      expect(e.isOtpSendLimited, isTrue);
      expect(e.resendCooldown, 42);
      expect(e.blockedUntil, isNull);
    });

    test('otp_blocked carries blocked_until in UTC', () async {
      final e = await fixtures.apiException(AuthErrorCode.otpBlocked);
      expect(e.statusCode, 429);
      expect(e.isOtpSendLimited, isTrue);
      expect(e.resendCooldown, isNull);
      expect(e.blockedUntil, DateTime.utc(2026, 12, 14, 10, 30));
      expect(e.blockedUntil!.isUtc, isTrue);
    });

    test('otp_invalid carries attempts_remaining', () async {
      final e = await fixtures.apiException(AuthErrorCode.otpInvalid);
      expect(e.attemptsRemaining, 3);
      expect(e.isOtpSendLimited, isFalse);
    });

    test('too_many_attempts carries retry_after', () async {
      final e = await fixtures.apiException(AuthErrorCode.tooManyAttempts);
      expect(e.retryAfter, 900);
    });

    test('errors without data read as null', () async {
      final e = await fixtures.apiException(AuthErrorCode.otpExpired);
      expect(e.resendCooldown, isNull);
      expect(e.blockedUntil, isNull);
      expect(e.attemptsRemaining, isNull);
    });

    test('every auth error code has a fixture', () async {
      for (final code in [
        AuthErrorCode.phoneTaken,
        AuthErrorCode.emailTaken,
        AuthErrorCode.accountNotFound,
        AuthErrorCode.invalidCredentials,
        AuthErrorCode.tooManyAttempts,
        AuthErrorCode.invalidResetToken,
        AuthErrorCode.otpCooldown,
        AuthErrorCode.otpBlocked,
        AuthErrorCode.otpSendFailed,
        AuthErrorCode.otpInvalid,
        AuthErrorCode.otpExpired,
        AuthErrorCode.otpMaxAttempts,
        AuthErrorCode.otpNotFound,
      ]) {
        final e = await fixtures.apiException(code);
        expect(e.errorCode, code);
      }
    });
  });

  group('enums', () {
    test('OtpPurpose', () {
      expect(OtpPurpose.register.wire, 'register');
      expect(OtpPurpose.tryParse('reset'), OtpPurpose.reset);
      expect(OtpPurpose.tryParse('login'), isNull);
      expect(OtpPurpose.tryParse(null), isNull);
    });

    test('OtpChannel: unknown is SMS', () {
      expect(OtpChannel.parse('whatsapp'), OtpChannel.whatsapp);
      expect(OtpChannel.parse('sms'), OtpChannel.sms);
      expect(OtpChannel.parse('telegram'), OtpChannel.sms);
      expect(OtpChannel.parse(null), OtpChannel.sms);
    });
  });

  group('tolerant parsing', () {
    test('OtpSendResult defaults timings and requires phone', () {
      final sent = OtpSendResult.fromJson({
        'phone': '+962791234567',
        'resend_cooldown': '30',
      });
      expect(sent.channel, OtpChannel.sms);
      expect(sent.resendCooldown, 30);
      expect(sent.expiresIn, OtpSendResult.defaultExpiresIn);
      expect(sent.sendsRemaining, isNull);
      expect(() => OtpSendResult.fromJson({}), throwsFormatException);
    });

    test('AuthResult requires token and user', () {
      expect(
        () => AuthResult.fromJson({
          'user': {'id': 1, 'phone': '+962791234567'},
        }),
        throwsFormatException,
      );
      expect(
        () => AuthResult.fromJson({'token': '1|x'}),
        throwsFormatException,
      );
    });

    test('AuthResult.toString hides the token', () {
      final result = AuthResult.fromJson({
        'token': '1|secret',
        'user': {'id': 1, 'phone': '+962791234567'},
      });
      expect(result.toString(), isNot(contains('secret')));
    });

    test('ResetToken requires reset_token', () {
      expect(() => ResetToken.fromJson({}), throwsFormatException);
      expect(
        ResetToken.fromJson({'reset_token': 'x'}).expiresIn,
        ResetToken.defaultExpiresIn,
      );
    });

    test('Me without esims counts zero', () {
      final me = Me.fromJson({
        'user': {'id': 1, 'phone': '+962791234567'},
      });
      expect(me.esims, EsimCounts.zero);
      expect(() => Me.fromJson({}), throwsFormatException);
    });

    test('RegisterCheck: only true offers WhatsApp', () {
      expect(
        RegisterCheck.fromJson({
          'phone': '+962791234567',
          'whatsapp_available': 'yes',
        }).whatsappAvailable,
        isFalse,
      );
      expect(() => RegisterCheck.fromJson({}), throwsFormatException);
    });
  });

  group('RegistrationDraft', () {
    const draft = RegistrationDraft(
      name: 'Sara Khaled',
      email: 'sara@example.com',
      phone: '+962795550101',
      password: 'secret-pass',
      acceptTerms: true,
    );

    test('toJson has every register field', () {
      expect(draft.toJson(), {
        'name': 'Sara Khaled',
        'email': 'sara@example.com',
        'phone': '+962795550101',
        'password': 'secret-pass',
        'password_confirmation': 'secret-pass',
        'accept_terms': true,
      });
    });

    test('toJson leaves out a missing email', () {
      const noEmail = RegistrationDraft(
        name: 'Sara Khaled',
        phone: '+962795550101',
        password: 'secret-pass',
        acceptTerms: true,
      );
      expect(noEmail.toJson().containsKey('email'), isFalse);
      expect(noEmail.withPhone('+962790000001').email, isNull);
    });

    test('withPhone keeps the other fields', () {
      final normalised = draft.withPhone('+962790000001');
      expect(normalised.phone, '+962790000001');
      expect(normalised.name, draft.name);
      expect(normalised.password, draft.password);
      expect(normalised, isNot(draft));
    });

    test('toString hides the password', () {
      expect(draft.toString(), isNot(contains('secret-pass')));
    });
  });

  test('ApiException without data has no OTP timing', () {
    const e = ApiException(errorCode: AuthErrorCode.otpCooldown);
    expect(e.resendCooldown, isNull);
    expect(e.isOtpSendLimited, isTrue);
  });
}
