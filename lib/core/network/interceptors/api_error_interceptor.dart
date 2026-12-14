// Maps every Dio error to an `ApiException` (API.md §1.2, §1.7).

import 'package:dio/dio.dart';

import '../api_exception.dart';

/// Puts the [ApiException] for each error into [DioException.error], so the
/// interceptors after it and the repositories read one parsed error.
///
/// Dio always throws a [DioException]; repositories rethrow
/// [ApiDioException.apiException]:
///
/// ```dart
/// try {
///   final response = await dio.get<Object?>('/home');
///   return ApiResponse.parse(response.data, Home.fromJson);
/// } on DioException catch (e) {
///   throw e.apiException;
/// }
/// ```
class ApiErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.error is ApiException) {
      handler.next(err);
      return;
    }
    handler.next(err.copyWith(error: apiExceptionFromDio(err)));
  }
}

/// The [ApiException] for a Dio error:
///
/// - With a response: read from the error envelope
///   ([ApiException.fromResponse]).
/// - Cancelled: [ApiErrorCode.cancelled].
/// - No response (offline, timeout, TLS): [ApiErrorCode.networkError].
ApiException apiExceptionFromDio(DioException err) {
  final response = err.response;
  if (response != null) {
    return ApiException.fromResponse(
      statusCode: response.statusCode,
      body: response.data,
    );
  }
  return ApiException(
    errorCode: err.type == DioExceptionType.cancel
        ? ApiErrorCode.cancelled
        : ApiErrorCode.networkError,
  );
}

extension ApiDioException on DioException {
  /// This error as an [ApiException]: the one [ApiErrorInterceptor] stored,
  /// or mapped now.
  ApiException get apiException {
    final e = error;
    return e is ApiException ? e : apiExceptionFromDio(this);
  }
}
