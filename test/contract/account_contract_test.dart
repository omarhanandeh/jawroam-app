// T-R.1: DioAccountRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';

import 'contract.dart';

void _expectProfile(Object? result, SuccessCase c) {
  final user = result! as User;
  final json = c.data['user'] as Map<String, dynamic>;
  expect(user.id, json['id']);
  expect(user.name, json['name']);
  expect(user.email, json['email']);
  expect(user.phone, json['phone']);
  expect(user.locale, json['locale']);
}

final accountContract = RepositoryContract<DioAccountRepository>(
  name: 'DioAccountRepository',
  build: DioAccountRepository.new,
  endpoints: [
    EndpointContract(
      method: 'PATCH',
      path: '/profile',
      call: (repo, _) =>
          repo.updateProfile(email: 'new@example.com', currentPassword: 'pw'),
      successes: const [SuccessCase('profile.json')],
      errors: const {
        'email_taken',
        'too_many_attempts',
        'validation_failed',
        'wrong_password',
      },
      verify: _expectProfile,
    ),
    EndpointContract(
      method: 'PUT',
      path: '/profile/password',
      call: (repo, _) => repo.changePassword(
        currentPassword: 'old-pass',
        password: 'new-pass',
      ),
      successes: const [SuccessCase('empty_ok.json')],
      errors: const {
        'password_unchanged',
        'too_many_attempts',
        'validation_failed',
        'wrong_password',
      },
      verify: (_, _) {},
    ),
    EndpointContract(
      method: 'PATCH',
      path: '/settings',
      call: (repo, _) => repo.updateSettings(locale: 'en'),
      successes: const [SuccessCase('profile.json')],
      verify: _expectProfile,
    ),
    EndpointContract(
      method: 'POST',
      path: '/account/delete',
      call: (repo, _) => repo.deleteAccount(currentPassword: 'pw'),
      successes: const [SuccessCase('empty_ok.json')],
      errors: const {
        'account_has_open_orders',
        'too_many_attempts',
        'wrong_password',
      },
      verify: (_, _) {},
    ),
  ],
);

void main() => runContract(accountContract);
