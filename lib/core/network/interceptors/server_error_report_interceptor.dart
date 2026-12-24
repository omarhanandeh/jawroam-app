// Reports backend failures (HTTP 5xx) to crash reporting as non-fatals,
// except planned maintenance (503 `maintenance`).

import 'package:dio/dio.dart';

import '../api_exception.dart';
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
/// Neither is 503 `maintenance` (API.md §1.2; a JSON 503 without an
/// `error_code`, as Laravel's maintenance mode answers, counts as one):
/// during a maintenance window every call of every phone gets it, which
/// would bury the real issues. Any other 503 is reported:
/// `currency_unavailable`, or a proxy's HTML page (the backend is down
/// unplanned).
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
    final maintenance =
        status == 503 && e.errorCode == ApiErrorCode.maintenance;
    if (status != null && status >= 500 && status < 600 && !maintenance) {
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
