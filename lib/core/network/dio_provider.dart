// The Dio client for the real API (API.md §1).

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/update_required_provider.dart';
import '../diagnostics/crash_reporter.dart';
import '../locale/locale_provider.dart';
import '../session/session_provider.dart';
import '../storage/device_id.dart';
import 'interceptors/api_error_interceptor.dart';
import 'interceptors/auth_token_interceptor.dart';
import 'interceptors/client_headers_interceptor.dart';
import 'interceptors/logging_interceptor.dart';
import 'interceptors/server_error_report_interceptor.dart';
import 'interceptors/session_expiry_interceptor.dart';
import 'interceptors/update_required_interceptor.dart';
import 'server_clock.dart';

export 'interceptors/api_error_interceptor.dart' show ApiDioException;
export 'interceptors/client_headers_interceptor.dart' show ClientInfo;
export 'interceptors/server_error_report_interceptor.dart'
    show ApiServerFailure;
export 'interceptors/session_expiry_interceptor.dart'
    show OnSignedOut, SignedOutReason;

/// Builds the API client.
///
/// Every value that changes while the app runs is a getter, read per
/// request. Interceptors run in this order:
///
/// 1. [ClientHeadersInterceptor]: `Accept`, `Accept-Language`, `X-Platform`,
///    `X-App-Version`, `X-Device-Model`, `X-Device-Id` (from [deviceId]).
/// 2. [AuthTokenInterceptor]: `Authorization: Bearer <token>`.
/// 3. [ApiErrorInterceptor]: every error becomes an `ApiException`.
/// 4. [SessionExpiryInterceptor]: 401 `unauthenticated` / 403
///    `account_suspended` → [onSignedOut].
/// 5. [UpdateRequiredInterceptor]: 426 `update_required` →
///    [onUpdateRequired].
/// 6. [ServerErrorReportInterceptor], when there's [onServerError]: 5xx
///    answers are reported to crash reporting.
/// 7. [LoggingInterceptor], when [log] is `true`.
///
/// With [onServerTime], a [ServerClockInterceptor] after the token reads
/// each answer's `Date` header.
Dio createApiDio({
  required String baseUrl,
  required ClientInfo clientInfo,
  required String Function() languageCode,
  required String? Function() token,
  required OnSignedOut onSignedOut,
  required void Function() onUpdateRequired,
  Future<String?> Function()? deviceId,
  void Function(ApiServerFailure failure, StackTrace stack)? onServerError,
  void Function(DateTime serverNow)? onServerTime,
  bool log = false,
  HttpClientAdapter? adapter,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      // Non-2xx statuses throw; ApiErrorInterceptor reads their body.
      responseType: ResponseType.json,
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll([
    ClientHeadersInterceptor(
      clientInfo: clientInfo,
      languageCode: languageCode,
      deviceId: deviceId,
    ),
    AuthTokenInterceptor(token: token),
    if (onServerTime != null)
      ServerClockInterceptor(onServerTime: onServerTime),
    ApiErrorInterceptor(),
    SessionExpiryInterceptor(token: token, onSignedOut: onSignedOut),
    UpdateRequiredInterceptor(onUpdateRequired: onUpdateRequired),
    if (onServerError != null)
      ServerErrorReportInterceptor(report: onServerError),
    if (log) LoggingInterceptor(),
  ]);
  return dio;
}

/// The device's [ClientInfo]. `main()` reads it with `loadClientInfo()`
/// (`core/utils/device_info.dart`) and overrides this provider.
final clientInfoProvider = Provider<ClientInfo>((ref) {
  throw UnimplementedError(
    'Override clientInfoProvider with loadClientInfo() in main()',
  );
});

/// The language sent as `Accept-Language`: the app's current language.
final apiLanguageCodeProvider = Provider<String>(
  (ref) => ref.watch(localeProvider.select((l) => l.languageCode)),
);

/// The session token, or `null` for a guest.
final apiTokenProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.token)),
);

/// Called when the server ends the session: moves the session to guest with
/// the reason (and, for `account_suspended`, the server's message).
final onSignedOutProvider = Provider<OnSignedOut>(
  (ref) =>
      (reason, message) =>
          ref.read(sessionProvider.notifier).expire(reason, message),
);

/// Called on 426 `update_required`: sets [updateRequiredProvider], and the
/// router then shows `/update-required`.
final onUpdateRequiredProvider = Provider<void Function()>(
  (ref) =>
      () => ref.read(updateRequiredProvider.notifier).require(),
);

/// The API client. Only the real (Dio) repositories read it; in mock mode
/// there may be no `API_BASE_URL`.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(appConfigProvider).apiUrl;
  if (baseUrl == null) {
    throw StateError('dioProvider needs API_BASE_URL (mock mode has none)');
  }
  final reporter = ref.watch(crashReporterProvider);
  final dio = createApiDio(
    baseUrl: baseUrl,
    clientInfo: ref.watch(clientInfoProvider),
    deviceId: ref.watch(deviceIdStoreProvider).read,
    languageCode: () => ref.read(apiLanguageCodeProvider),
    token: () => ref.read(apiTokenProvider),
    onSignedOut: (reason, message) =>
        ref.read(onSignedOutProvider)(reason, message),
    onUpdateRequired: () => ref.read(onUpdateRequiredProvider)(),
    onServerError: reporter.enabled
        ? (failure, stack) => reporter.recordError(failure, stack)
        : null,
    onServerTime: ref.watch(serverClockProvider).sync,
    log: kDebugMode,
  );
  ref.onDispose(dio.close);
  return dio;
});
