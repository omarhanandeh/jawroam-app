// The error envelope (API.md §1.2) and the common error codes (§1.7).

import 'dart:convert';

/// Error codes the app branches on that apply to every endpoint (API.md §1.7).
///
/// Endpoint-specific codes are compared as strings where they're handled.
/// An unknown code is kept as-is in [ApiException.errorCode].
abstract final class ApiErrorCode {
  static const String unauthenticated = 'unauthenticated';
  static const String accountSuspended = 'account_suspended';
  static const String notFound = 'not_found';
  static const String validationFailed = 'validation_failed';
  static const String invalidClient = 'invalid_client';
  static const String updateRequired = 'update_required';
  static const String tooManyRequests = 'too_many_requests';
  static const String serverError = 'server_error';
  static const String maintenance = 'maintenance';

  /// Made up by the app, never sent by the server: there was no response
  /// (offline, timeout, TLS failure).
  static const String networkError = 'network_error';

  /// Made up by the app, never sent by the server: the request was cancelled.
  static const String cancelled = 'cancelled';
}

/// An error from the API:
///
/// ```json
/// { "status": false, "message": "…", "error_code": "otp_cooldown",
///   "errors": { "phone": ["…"] }, "data": { "resend_cooldown": 42 } }
/// ```
///
/// The app branches on [errorCode], never on [message].
class ApiException implements Exception {
  const ApiException({
    required this.errorCode,
    this.statusCode,
    this.message,
    this.errors = const {},
    this.data,
  });

  /// A `server_error` the app made up because the response couldn't be read
  /// (not JSON, or not an error envelope). It has no server [message]; the UI
  /// shows its own generic text.
  const ApiException.serverError({this.statusCode})
    : errorCode = ApiErrorCode.serverError,
      message = null,
      errors = const {},
      data = null;

  /// Parses an error response.
  ///
  /// [body] may be the decoded JSON, or a raw string that is decoded here. A
  /// body that isn't a JSON object gives [ApiException.serverError]. A JSON
  /// object without `error_code` gets one from the HTTP status
  /// ([codeForStatus]).
  factory ApiException.fromResponse({int? statusCode, Object? body}) {
    final json = decodeJsonObject(body);
    if (json == null) return ApiException.serverError(statusCode: statusCode);
    return ApiException.fromJson(json, statusCode: statusCode);
  }

  /// Parses a decoded error envelope.
  factory ApiException.fromJson(Map<String, dynamic> json, {int? statusCode}) {
    final code = json['error_code'];
    final message = json['message'];
    final data = json['data'];
    return ApiException(
      statusCode: statusCode,
      errorCode: code is String && code.isNotEmpty
          ? code
          : codeForStatus(statusCode),
      message: message is String && message.isNotEmpty ? message : null,
      errors: _parseErrors(json['errors']),
      data: data is Map ? Map<String, dynamic>.from(data) : null,
    );
  }

  /// The HTTP status, or `null` when there was no response.
  final int? statusCode;

  /// The `error_code`, in `snake_case`. Unknown codes are kept as-is.
  final String errorCode;

  /// The server's localised message, safe to show. `null` when the server
  /// sent none (see [ApiException.serverError]).
  final String? message;

  /// Field errors, only with 422 `validation_failed`: field name → messages.
  final Map<String, List<String>> errors;

  /// Extra values for some codes (API.md §1.2), for example
  /// `resend_cooldown`, `blocked_until`, `retry_after`, `attempts_remaining`.
  final Map<String, dynamic>? data;

  /// The first message for [field], or `null`.
  String? fieldError(String field) {
    final list = errors[field];
    return list == null || list.isEmpty ? null : list.first;
  }

  /// `data.retry_after` in seconds (lockouts and rate limits), or `null`.
  int? get retryAfter => dataInt('retry_after');

  /// `data[key]` as an int (accepts whole numbers sent as doubles or
  /// strings), or `null`.
  int? dataInt(String key) => _asInt(data?[key]);

  /// `data[key]` as a UTC [DateTime] (ISO 8601, API.md §1.4), or `null`.
  DateTime? dataDateTime(String key) {
    final value = data?[key];
    return value is String ? DateTime.tryParse(value)?.toUtc() : null;
  }

  /// The common code for an HTTP status, used when a JSON error has no
  /// `error_code`.
  static String codeForStatus(int? statusCode) {
    return switch (statusCode) {
      401 => ApiErrorCode.unauthenticated,
      404 => ApiErrorCode.notFound,
      422 => ApiErrorCode.validationFailed,
      426 => ApiErrorCode.updateRequired,
      429 => ApiErrorCode.tooManyRequests,
      503 => ApiErrorCode.maintenance,
      _ => ApiErrorCode.serverError,
    };
  }

  @override
  String toString() =>
      'ApiException($statusCode $errorCode${message == null ? '' : ': $message'})';
}

/// [body] as a JSON object, decoding it first when it's a string. `null` when
/// it isn't a JSON object (HTML error pages, empty bodies, bare arrays…).
Map<String, dynamic>? decodeJsonObject(Object? body) {
  var value = body;
  if (value is String) {
    try {
      value = jsonDecode(value);
    } on FormatException {
      return null;
    }
  }
  return value is Map ? Map<String, dynamic>.from(value) : null;
}

Map<String, List<String>> _parseErrors(Object? raw) {
  if (raw is! Map) return const {};
  final result = <String, List<String>>{};
  raw.forEach((key, value) {
    final messages = switch (value) {
      final List<dynamic> list => [
        for (final item in list)
          if (item != null) item.toString(),
      ],
      null => const <String>[],
      _ => [value.toString()],
    };
    result[key.toString()] = messages;
  });
  return result;
}

int? _asInt(Object? value) {
  return switch (value) {
    final int v => v,
    final double v when v == v.roundToDouble() => v.toInt(),
    final String v => int.tryParse(v),
    _ => null,
  };
}
