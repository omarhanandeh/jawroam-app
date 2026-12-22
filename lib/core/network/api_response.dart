// The success envelope (API.md §1.2): `{ "status": true, "message": "OK", "data": { } }`.

import 'api_exception.dart';

/// A successful response whose body the app couldn't read, as reported to
/// crash reporting. Carries only what kind of problem it was: never the
/// body, nor the parser's message (a `FormatException` may quote the JSON,
/// with phone numbers and names in it).
class UnexpectedApiData implements Exception {
  const UnexpectedApiData(this.problem);

  /// For example `body is not a JSON object` or `TypeError in data parser`.
  final String problem;

  @override
  String toString() => 'UnexpectedApiData: $problem';
}

/// A successful API response with its parsed [data].
class ApiResponse<T> {
  const ApiResponse({required this.data, this.message});

  /// Called for each successful response the app can't read (see
  /// [UnexpectedApiData]). `main()` sets it when crash reporting runs; it
  /// stays `null` in mock mode and tests.
  static void Function(UnexpectedApiData error, StackTrace stack)?
  onUnexpectedData;

  /// Reads a response body. Used by both the Dio and the mock repositories.
  ///
  /// - A body that isn't a JSON object throws [ApiException.serverError].
  /// - `status` other than `true` throws the [ApiException] read from the
  ///   error envelope.
  /// - `data` that isn't an object throws [ApiException.serverError]
  ///   (API.md §1.2: never a bare array). A missing or `null` `data` is read
  ///   as `{}`.
  /// - Otherwise `data` is passed to [parseData]. A [FormatException] or
  ///   [TypeError] from it throws [ApiException.serverError].
  ///
  /// Each of these `server_error`s (but not the error envelope) is also
  /// passed to [onUnexpectedData].
  ///
  /// [body] may be decoded JSON or a raw string. [statusCode] is kept on any
  /// [ApiException] thrown.
  factory ApiResponse.parse(
    Object? body,
    T Function(Map<String, dynamic> data) parseData, {
    int? statusCode,
  }) {
    final json = decodeJsonObject(body);
    if (json == null) {
      _report('body is not a JSON object', StackTrace.current);
      throw ApiException.serverError(statusCode: statusCode);
    }
    if (json['status'] != true) {
      throw ApiException.fromJson(json, statusCode: statusCode);
    }

    final rawData = json['data'];
    if (rawData != null && rawData is! Map) {
      _report('data is not an object', StackTrace.current);
      throw ApiException.serverError(statusCode: statusCode);
    }
    final data = rawData == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(rawData as Map);
    final T parsed;
    try {
      parsed = parseData(data);
    } on FormatException catch (_, stack) {
      // A `data` the model can't read is a broken response, not a crash.
      _report('FormatException in data parser', stack);
      throw ApiException.serverError(statusCode: statusCode);
    } on TypeError catch (e, stack) {
      // A cast in the model failed. The message names types only.
      _report('TypeError in data parser: $e', stack);
      throw ApiException.serverError(statusCode: statusCode);
    }
    final message = json['message'];
    return ApiResponse(
      data: parsed,
      message: message is String && message.isNotEmpty ? message : null,
    );
  }

  static void _report(String problem, StackTrace stack) =>
      onUnexpectedData?.call(UnexpectedApiData(problem), stack);

  /// The parsed `data`.
  final T data;

  /// The short localised `message`. The app may show it in a toast but never
  /// parses it.
  final String? message;
}
