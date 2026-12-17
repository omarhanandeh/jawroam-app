// Error fixtures (`assets/mock_api/errors/<error_code>.json`) as
// `ApiException`s.

import '../network/api_exception.dart';
import 'mock_delay.dart';
import 'mock_fixtures.dart';

extension MockErrors on MockFixtures {
  /// Waits [MockDelay], then throws the [ApiException] of the error fixture
  /// for [errorCode], with its HTTP status, as the real API would:
  ///
  /// ```dart
  /// if (password == 'wrong-pass') return _fixtures.fail('invalid_credentials');
  /// ```
  Future<Never> fail(String errorCode) async {
    await MockDelay.wait();
    throw await apiException(errorCode);
  }

  /// The [ApiException] of the error fixture for [errorCode], without
  /// waiting or throwing.
  Future<ApiException> apiException(String errorCode) async {
    final fixture = await load('errors/$errorCode.json');
    return ApiException.fromResponse(
      statusCode: fixture['http_status'] as int,
      body: fixture['body'],
    );
  }
}

extension MockFieldErrors on MockFixtures {
  /// Waits [MockDelay], then throws 422 `validation_failed` (its fixture's
  /// status and message) with [message] on [field], as Laravel's validator
  /// would.
  Future<Never> failField(String field, String message) async {
    await MockDelay.wait();
    final base = await apiException(ApiErrorCode.validationFailed);
    throw ApiException(
      errorCode: base.errorCode,
      statusCode: base.statusCode,
      message: base.message,
      errors: {
        field: [message],
      },
    );
  }
}
