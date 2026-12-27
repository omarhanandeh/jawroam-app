// T-R.1: DioAuthRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';

import 'contract.dart';

const _phone = '+962795550101';

const _draft = RegistrationDraft(
  name: 'Omar',
  email: 'omar@example.com',
  phone: _phone,
  password: 'secret-pass',
  acceptTerms: true,
);

/// The fixture's user, field by field.
void _expectUser(User user, Map<String, dynamic> json) {
  expect(user.id, json['id']);
  expect(user.name, json['name']);
  expect(user.email, json['email']);
  expect(user.phone, json['phone']);
  expect(user.phoneVerified, json['phone_verified']);
  expect(user.locale, json['locale']);
}

void _expectAuth(Object? result, SuccessCase c) {
  final auth = result! as AuthResult;
  expect(auth.token, c.data['token']);
  _expectUser(auth.user, c.data['user'] as Map<String, dynamic>);
}

final authContract = RepositoryContract<DioAuthRepository>(
  name: 'DioAuthRepository',
  build: DioAuthRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'POST',
      path: '/auth/register',
      call: (repo, _) => repo.register(_draft),
      successes: const [SuccessCase('auth_register.json')],
      errors: const {
        'email_taken',
        'phone_taken',
        'too_many_requests',
        'validation_failed',
      },
      verify: (result, c) {
        final check = result! as RegisterCheck;
        expect(check.phone, c.data['phone']);
        expect(check.whatsappAvailable, c.data['whatsapp_available']);
      },
    ),
    EndpointContract(
      method: 'POST',
      path: '/auth/otp/send',
      call: (repo, _) => repo.sendOtp(
        phone: _phone,
        purpose: OtpPurpose.register,
        channel: OtpChannel.whatsapp,
      ),
      successes: const [SuccessCase('auth_otp_send.json')],
      errors: const {
        'account_not_found',
        'otp_blocked',
        'otp_cooldown',
        'otp_send_failed',
        'phone_taken',
      },
      verify: (result, c) {
        final sent = result! as OtpSendResult;
        expect(sent.phone, c.data['phone']);
        expect(sent.channel.wire, c.data['channel']);
        expect(sent.expiresIn, c.data['expires_in']);
        expect(sent.resendCooldown, c.data['resend_cooldown']);
        expect(sent.sendsRemaining, c.data['sends_remaining']);
        expect(sent.blockedUntil, isNull);
      },
    ),
    EndpointContract(
      method: 'POST',
      path: '/auth/otp/verify',
      call: (repo, c) => c.fixture == 'auth_otp_verify_reset.json'
          ? repo.verifyOtp(
              phone: _phone,
              code: '123456',
              purpose: OtpPurpose.reset,
            )
          : repo.verifyOtp(
              phone: _phone,
              code: '123456',
              purpose: OtpPurpose.register,
              draft: _draft,
            ),
      successes: const [
        SuccessCase('auth_otp_verify_register.json', status: 201),
        SuccessCase('auth_otp_verify_reset.json'),
      ],
      errors: const {
        'email_taken',
        'otp_expired',
        'otp_invalid',
        'otp_max_attempts',
        'otp_not_found',
        'phone_taken',
        'validation_failed',
      },
      verify: (result, c) {
        switch (result) {
          case OtpVerifiedRegister(:final auth):
            expect(c.fixture, 'auth_otp_verify_register.json');
            _expectAuth(auth, c);
            expect(auth.user.phoneVerified, isTrue);
          case OtpVerifiedReset(:final resetToken):
            expect(c.fixture, 'auth_otp_verify_reset.json');
            expect(resetToken.token, c.data['reset_token']);
            expect(resetToken.expiresIn, c.data['expires_in']);
          default:
            fail('unexpected $result');
        }
      },
    ),
    EndpointContract(
      method: 'POST',
      path: '/auth/login',
      call: (repo, _) => repo.login(phone: _phone, password: 'secret-pass'),
      successes: const [SuccessCase('auth_login.json')],
      errors: const {
        'account_not_found',
        'account_suspended',
        'invalid_credentials',
        'too_many_attempts',
      },
      verify: _expectAuth,
    ),
    EndpointContract(
      method: 'POST',
      path: '/auth/reset-password',
      call: (repo, _) => repo.resetPassword(
        phone: _phone,
        resetToken: 'reset-token',
        password: 'new-secret',
      ),
      successes: const [SuccessCase('auth_reset_password.json')],
      errors: const {'invalid_reset_token', 'validation_failed'},
      verify: _expectAuth,
    ),
    EndpointContract(
      method: 'POST',
      path: '/auth/logout',
      call: (repo, _) => repo.logout(),
      successes: const [SuccessCase('empty_ok.json')],
      verify: (_, _) {},
    ),
    EndpointContract(
      method: 'GET',
      path: '/auth/me',
      call: (repo, _) => repo.me(),
      successes: const [SuccessCase('auth_me.json')],
      verify: (result, c) {
        final me = result! as Me;
        _expectUser(me.user, c.data['user'] as Map<String, dynamic>);
        final esims = c.data['esims'] as Map;
        expect(me.esims.total, esims['total']);
        expect(me.esims.awaitingPayment, esims['awaiting_payment']);
        expect(
          me.unreadNotifications,
          (c.data['notifications'] as Map)['unread_count'],
        );
      },
    ),
  ],
);

void main() => runContract(authContract);
