import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAdapter adapter;
  late Dio dio;

  setUp(() {
    adapter = FakeAdapter();
    dio = createApiDio(
      baseUrl: 'https://api.test/api/v1/mobile',
      clientInfo: testClient,
      languageCode: () => 'ar',
      token: () => null,
      onSignedOut: (_, _) {},
      onUpdateRequired: () {},
      adapter: adapter,
    );
  });

  test('the mock returns app_config.json', () async {
    final config = await MockAppConfigRepository(MockFixtures()).fetch();
    expect(config.links.devicesUrl, 'https://jawroam.com/ar/devices');
    expect(config.features, const FeatureFlags());
  });

  test('the Dio repository parses the same fixture', () async {
    final body = await MockFixtures().load('app_config.json');
    adapter.reply(200, body);

    final config = await DioAppConfigRepository(dio).fetch();

    expect(
      adapter.requests.single.uri.toString(),
      'https://api.test/api/v1/mobile/app-config',
    );
    expect(adapter.requests.single.method, 'GET');
    expect(config, await MockAppConfigRepository(MockFixtures()).fetch());
  });

  test('the Dio repository throws ApiException on failure', () async {
    adapter.reply(503, errorBody('maintenance'));
    await expectLater(
      DioAppConfigRepository(dio).fetch(),
      throwsA(
        isA<ApiException>().having((e) => e.errorCode, 'code', 'maintenance'),
      ),
    );

    adapter.fail(DioExceptionType.connectionTimeout);
    await expectLater(
      DioAppConfigRepository(dio).fetch(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.errorCode,
          'code',
          ApiErrorCode.networkError,
        ),
      ),
    );
  });
}
