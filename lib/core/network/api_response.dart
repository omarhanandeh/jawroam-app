// The success envelope (API.md §1.2): `{ "status": true, "message": "OK", "data": { } }`.

import 'api_exception.dart';

/// A successful API response with its parsed [data].
class ApiResponse<T> {
  const ApiResponse({required this.data, this.message});

  /// Reads a response body. Used by both the Dio and the mock repositories.
  ///
  /// - A body that isn't a JSON object throws [ApiException.serverError].
  /// - `status` other than `true` throws the [ApiException] read from the
  ///   error envelope.
  /// - `data` that isn't an object throws [ApiException.serverError]
  ///   (API.md §1.2: never a bare array). A missing or `null` `data` is read
  ///   as `{}`.
  /// - Otherwise `data` is passed to [parseData].
  ///
  /// [body] may be decoded JSON or a raw string. [statusCode] is kept on any
  /// [ApiException] thrown.
  factory ApiResponse.parse(
    Object? body,
    T Function(Map<String, dynamic> data) parseData, {
    int? statusCode,
  }) {
    final json = decodeJsonObject(body);
    if (json == null) throw ApiException.serverError(statusCode: statusCode);
    if (json['status'] != true) {
      throw ApiException.fromJson(json, statusCode: statusCode);
    }

    final rawData = json['data'];
    if (rawData != null && rawData is! Map) {
      throw ApiException.serverError(statusCode: statusCode);
    }
    final data = rawData == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(rawData as Map);
    final T parsed;
    try {
      parsed = parseData(data);
    } on FormatException {
      // A `data` the model can't read is a broken response, not a crash.
      throw ApiException.serverError(statusCode: statusCode);
    }
    final message = json['message'];
    return ApiResponse(
      data: parsed,
      message: message is String && message.isNotEmpty ? message : null,
    );
  }

  /// The parsed `data`.
  final T data;

  /// The short localised `message`. The app may show it in a toast but never
  /// parses it.
  final String? message;
}
