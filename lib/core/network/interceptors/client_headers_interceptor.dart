// The client headers sent on every request (API.md §1.1).

import 'package:dio/dio.dart';

/// What the app tells the server about itself: `X-Platform`,
/// `X-App-Version` and `X-Device-Model`.
///
/// T-0.8 reads the real values from the device.
class ClientInfo {
  const ClientInfo({
    required this.platform,
    required this.appVersion,
    this.deviceModel,
    this.manufacturer,
  });

  /// `ios` or `android`.
  final String platform;

  /// Semver, for example `1.0.0`.
  final String appVersion;

  /// For example `iPhone15,2`, or `null` when unknown.
  final String? deviceModel;

  /// The maker as the phone reports it, for example `samsung` or `HONOR`
  /// (`Build.MANUFACTURER`); `null` on iOS and when unknown. Not sent as a
  /// header: the install-steps page uses it to preselect the phone's brand.
  final String? manufacturer;

  @override
  String toString() =>
      'ClientInfo($platform, $appVersion, ${deviceModel ?? '-'})';
}

/// Adds `Accept`, `Accept-Language`, `X-Platform`, `X-App-Version` and
/// `X-Device-Model` to every request.
class ClientHeadersInterceptor extends Interceptor {
  ClientHeadersInterceptor({
    required this.clientInfo,
    required this.languageCode,
  });

  final ClientInfo clientInfo;

  /// The current language (`ar` or `en`). Read on every request, so a
  /// language switch applies to the next call.
  final String Function() languageCode;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final headers = options.headers;
    headers['Accept'] = 'application/json';
    headers['Accept-Language'] = languageCode();
    headers['X-Platform'] = clientInfo.platform;
    headers['X-App-Version'] = clientInfo.appVersion;
    final model = clientInfo.deviceModel;
    if (model != null && model.isNotEmpty) {
      headers['X-Device-Model'] = model;
    } else {
      headers.remove('X-Device-Model');
    }
    handler.next(options);
  }
}
