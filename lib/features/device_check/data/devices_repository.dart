// The supported-devices catalogue and the check for this phone:
// `GET /devices` (API.md §3.6) and `GET /devices/check` (§3.7). Both are
// public (🔓).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/device.dart';

/// What `GET /devices` answered.
class DevicesFetch {
  const DevicesFetch({required this.catalog, required this.data, this.etag});

  /// 304 Not Modified: the copy sent with `If-None-Match` is still current.
  const DevicesFetch.notModified() : catalog = null, data = null, etag = null;

  /// The new list; `null` when [notModified].
  final DeviceCatalog? catalog;

  /// The response's `data`, as received, for the copy kept on the phone.
  final Map<String, dynamic>? data;

  /// The response's `ETag`, sent back as `If-None-Match` next time.
  final String? etag;

  bool get notModified => catalog == null;
}

/// Reads the catalogue and checks this phone. Throws `ApiException` when a
/// request fails.
abstract class DevicesRepository {
  /// The whole list (not paginated). With [etag] (the last response's
  /// `ETag`) the server may answer [DevicesFetch.notModified].
  Future<DevicesFetch> fetchDevices({String? etag});

  /// This phone's support, from its model code [model] (iOS
  /// `utsname.machine`, Android `Build.MODEL`) on [platform] (`ios` or
  /// `android`). [manufacturer] is Android's `Build.MANUFACTURER`.
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  });
}

/// Answers from `devices.json` and `devices_check_<status>.json` (`_en` in
/// English, as the server localises brand names and notes).
///
/// The list's `ETag` is its `data_version` in quotes; sending it back
/// answers "not modified". The check knows three model codes
/// ([checkFixtures]); any other code is `unknown`.
class MockDevicesRepository implements DevicesRepository {
  MockDevicesRepository(this._fixtures);

  final MockFixtures _fixtures;

  /// `platform:model` → the check fixture it answers with.
  static const Map<String, String> checkFixtures = {
    'ios:iPhone16,1': 'devices_check_supported',
    'android:SM-A145F': 'devices_check_unsupported',
    'android:SM-A356E': 'devices_check_varies',
  };

  String get _suffix => _fixtures.languageCode?.call() == 'en' ? '_en' : '';

  @override
  Future<DevicesFetch> fetchDevices({String? etag}) async {
    final (catalog, data) = await _fixtures.data(
      'devices$_suffix.json',
      (data) => (DeviceCatalog.fromJson(data), data),
    );
    final current = '"${catalog.dataVersion}"';
    if (etag == current) return const DevicesFetch.notModified();
    return DevicesFetch(catalog: catalog, data: data, etag: current);
  }

  @override
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  }) async {
    final name = checkFixtures['$platform:$model'] ?? 'devices_check_unknown';
    final result = await _fixtures.data(
      '$name$_suffix.json',
      DeviceCheckResult.fromJson,
    );
    if (result.status != DeviceCheckStatus.unknown) return result;
    // The unknown fixture names a sample code; the server echoes the one sent.
    return DeviceCheckResult(status: DeviceCheckStatus.unknown, model: model);
  }
}

/// Calls the API.
class DioDevicesRepository implements DevicesRepository {
  DioDevicesRepository(this._dio);

  final Dio _dio;

  @override
  Future<DevicesFetch> fetchDevices({String? etag}) async {
    try {
      final response = await _dio.get<Object?>(
        '/devices',
        options: Options(
          headers: {'If-None-Match': ?etag},
          // A 304 has no body: read the text and parse it here.
          responseType: ResponseType.plain,
          validateStatus: (status) =>
              status != null &&
              (status == 304 || (status >= 200 && status < 300)),
        ),
      );
      if (response.statusCode == 304) return const DevicesFetch.notModified();
      final (catalog, data) = ApiResponse.parse(
        response.data,
        (data) => (DeviceCatalog.fromJson(data), data),
        statusCode: response.statusCode,
      ).data;
      return DevicesFetch(
        catalog: catalog,
        data: data,
        etag: response.headers.value('etag'),
      );
    } on DioException catch (e) {
      throw e.apiException;
    }
  }

  @override
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/devices/check',
        queryParameters: {
          'platform': platform,
          'model': model,
          'manufacturer': ?manufacturer,
        },
      );
      return ApiResponse.parse(
        response.data,
        DeviceCheckResult.fromJson,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [DevicesRepository] for the current [ApiMode].
final devicesRepositoryProvider = Provider<DevicesRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockDevicesRepository(ref.watch(mockFixturesProvider)),
    ApiMode.real => DioDevicesRepository(ref.watch(dioProvider)),
  };
});
