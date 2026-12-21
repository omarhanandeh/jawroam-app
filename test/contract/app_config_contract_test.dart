// T-R.1: DioAppConfigRepository against the API.md fixtures.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';

import 'contract.dart';

final appConfigContract = RepositoryContract<DioAppConfigRepository>(
  name: 'DioAppConfigRepository',
  build: DioAppConfigRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/app-config',
      call: (repo, _) => repo.fetch(),
      successes: const [SuccessCase('app_config.json')],
      verify: (result, c) {
        final config = result! as RemoteAppConfig;
        final data = c.data;
        final min = data['min_app_version'] as Map;
        expect(config.minAppVersion.ios, min['ios']);
        expect(config.minAppVersion.android, min['android']);
        expect(config.features.cardPayment, false);
        expect(config.features.savedCards, false);
        expect(config.features.pushNotifications, false);
        expect(config.legal.termsUrl, (data['legal'] as Map)['terms_url']);
        final support = data['support'] as Map;
        expect(config.support.whatsappNumber, support['whatsapp_number']);
        expect(config.support.whatsappUrl, support['whatsapp_url']);
        expect(config.links.devicesUrl, (data['links'] as Map)['devices_url']);
      },
    ),
  ],
);

void main() => runContract(appConfigContract);
