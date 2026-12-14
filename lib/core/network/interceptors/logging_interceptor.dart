// Debug logging of API calls.

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_error_interceptor.dart';

/// Logs one line per call: method, path, status, `error_code` and time.
///
/// Never logs headers or bodies, so tokens, passwords and OTP codes stay out
/// of the log. Added only in debug builds.
class LoggingInterceptor extends Interceptor {
  LoggingInterceptor({void Function(String line)? log})
    : _log = log ?? debugPrint;

  final void Function(String line) _log;

  static const _startKey = 'logging_interceptor_start';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    _log('[api] ${_call(options)} → ${response.statusCode}${_took(options)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final e = err.apiException;
    _log(
      '[api] ${_call(options)} → ${e.statusCode ?? '-'} '
      '${e.errorCode}${_took(options)}',
    );
    handler.next(err);
  }

  static String _call(RequestOptions options) =>
      '${options.method} ${options.uri.path}';

  static String _took(RequestOptions options) {
    final start = options.extra[_startKey];
    if (start is! DateTime) return '';
    return ' (${DateTime.now().difference(start).inMilliseconds} ms)';
  }
}
