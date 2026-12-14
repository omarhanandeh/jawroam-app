// `GET /app-config` (API.md §3.1).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/config/remote_app_config.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';

/// Loads the server's app configuration.
abstract class AppConfigRepository {
  /// Throws `ApiException` when the request fails.
  Future<RemoteAppConfig> fetch();
}

/// Answers from `assets/mock_api/app_config.json`.
class MockAppConfigRepository implements AppConfigRepository {
  MockAppConfigRepository(this._fixtures);

  final MockFixtures _fixtures;

  @override
  Future<RemoteAppConfig> fetch() =>
      _fixtures.data('app_config.json', RemoteAppConfig.fromJson);
}

/// Calls the API.
class DioAppConfigRepository implements AppConfigRepository {
  DioAppConfigRepository(this._dio);

  final Dio _dio;

  @override
  Future<RemoteAppConfig> fetch() async {
    try {
      final response = await _dio.get<Object?>('/app-config');
      return ApiResponse.parse(
        response.data,
        RemoteAppConfig.fromJson,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [AppConfigRepository] for the current [ApiMode].
final appConfigRepositoryProvider = Provider<AppConfigRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockAppConfigRepository(ref.watch(mockFixturesProvider)),
    ApiMode.real => DioAppConfigRepository(ref.watch(dioProvider)),
  };
});
