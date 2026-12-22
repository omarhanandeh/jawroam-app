// Reports backend failures (HTTP 5xx) to crash reporting as non-fatals.

import 'package:dio/dio.dart';

import 'api_error_interceptor.dart';

/// A failed API call with a 5xx status, as reported. Holds no request or
/// response data: only the method, the path template, the status and the
/// server's `error_code`.
class ApiServerFailure implements Exception {
  const ApiServerFailure({
    required this.method,
    required this.path,
    required this.statusCode,
    required this.errorCode,
  });

  final String method;

  /// The path with ids replaced, for example `/orders/:id/usage`
  /// ([apiPathTemplate]).
  final String path;
  final int statusCode;
  final String errorCode;

  @override
  String toString() =>
      'ApiServerFailure: $statusCode $errorCode on $method $path';
}

/// Calls [report] for each response with a 5xx status. 4xx answers
/// (validation, not found, rate limits…) and calls without a response
/// (offline, timeouts) aren't reported: they aren't backend failures.
///
/// Runs after [ApiErrorInterceptor]. The stack trace is the one where the
/// request was made, so each endpoint's repository method gets its own
/// issue.
class ServerErrorReportInterceptor extends Interceptor {
  ServerErrorReportInterceptor({required this.report});

  final void Function(ApiServerFailure failure, StackTrace stack) report;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final e = err.apiException;
    final status = e.statusCode;
    if (status != null && status >= 500 && status < 600) {
      final options = err.requestOptions;
      report(
        ApiServerFailure(
          method: options.method,
          path: apiPathTemplate(options.path),
          statusCode: status,
          errorCode: e.errorCode,
        ),
        err.stackTrace,
      );
    }
    handler.next(err);
  }
}

/// [path] without its query, with each segment that has a digit or is
/// longer than 24 characters replaced by `:id`: `/orders/123/usage` gives
/// `/orders/:id/usage`, and an ICCID or a token in a path never leaves the
/// phone.
String apiPathTemplate(String path) {
  final uri = Uri.tryParse(path);
  final raw = uri?.path ?? path.split('?').first;
  return raw
      .split('/')
      .map((s) => s.contains(RegExp(r'\d')) || s.length > 24 ? ':id' : s)
      .join('/');
}
