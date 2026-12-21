// T-6.2: DioPushTokensRepository against the API.md fixtures.

import 'package:jawroam_app/features/notifications/data/push_tokens_repository.dart';

import 'contract.dart';

final pushTokensContract = RepositoryContract<DioPushTokensRepository>(
  name: 'DioPushTokensRepository',
  build: DioPushTokensRepository.new,
  endpoints: [
    EndpointContract(
      method: 'POST',
      path: '/push-tokens',
      call: (repo, _) => repo.register(
        const PushTokenRegistration(
          token: 'fcm-token',
          platform: 'android',
          locale: 'ar',
          appVersion: '1.1.0',
        ),
      ),
      successes: const [SuccessCase('empty_ok.json')],
      errors: const {'validation_failed'},
      verify: (_, _) {},
    ),
    EndpointContract(
      method: 'DELETE',
      path: '/push-tokens',
      call: (repo, _) => repo.remove(),
      successes: const [SuccessCase('empty_ok.json')],
      verify: (_, _) {},
    ),
  ],
);

void main() => runContract(pushTokensContract);
