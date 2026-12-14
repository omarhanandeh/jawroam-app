import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';

void main() {
  group('error envelope', () {
    test('with errors (422 validation_failed)', () {
      final e = ApiException.fromResponse(
        statusCode: 422,
        body: {
          'status': false,
          'message': 'The given data was invalid.',
          'error_code': 'validation_failed',
          'errors': {
            'phone': ['The phone is invalid.', 'Second message.'],
            'email': ['The email is taken.'],
          },
        },
      );
      expect(e.statusCode, 422);
      expect(e.errorCode, ApiErrorCode.validationFailed);
      expect(e.message, 'The given data was invalid.');
      expect(e.errors['phone'], ['The phone is invalid.', 'Second message.']);
      expect(e.fieldError('phone'), 'The phone is invalid.');
      expect(e.fieldError('email'), 'The email is taken.');
      expect(e.fieldError('name'), isNull);
      expect(e.data, isNull);
    });

    test('with data (otp_cooldown)', () {
      final e = ApiException.fromResponse(
        statusCode: 429,
        body: {
          'status': false,
          'message': 'Wait before asking for a new code.',
          'error_code': 'otp_cooldown',
          'data': {
            'resend_cooldown': 42,
            'blocked_until': '2026-12-11T10:30:00+00:00',
          },
        },
      );
      expect(e.errorCode, 'otp_cooldown');
      expect(e.errors, isEmpty);
      expect(e.dataInt('resend_cooldown'), 42);
      expect(
        e.dataDateTime('blocked_until'),
        DateTime.utc(2026, 12, 11, 10, 30),
      );
    });

    test('with data holding null values', () {
      final e = ApiException.fromJson({
        'status': false,
        'message': 'Wait.',
        'error_code': 'otp_cooldown',
        'data': {'resend_cooldown': 42, 'blocked_until': null},
      });
      expect(e.data, containsPair('blocked_until', null));
      expect(e.dataDateTime('blocked_until'), isNull);
    });

    test('without errors or data', () {
      final e = ApiException.fromResponse(
        statusCode: 401,
        body: {
          'status': false,
          'message': 'Please log in again.',
          'error_code': 'unauthenticated',
        },
      );
      expect(e.errorCode, ApiErrorCode.unauthenticated);
      expect(e.message, 'Please log in again.');
      expect(e.errors, isEmpty);
      expect(e.data, isNull);
    });

    test('retry_after from lockouts and rate limits', () {
      final e = ApiException.fromJson({
        'status': false,
        'message': 'Too many attempts.',
        'error_code': 'too_many_attempts',
        'data': {'retry_after': 840},
      });
      expect(e.retryAfter, 840);
    });

    test('data values sent as strings or whole doubles are read as ints', () {
      final e = ApiException.fromJson({
        'status': false,
        'message': 'x',
        'error_code': 'otp_invalid',
        'data': {'a': '3', 'b': 4.0, 'c': 4.5, 'd': 'x'},
      });
      expect(e.dataInt('a'), 3);
      expect(e.dataInt('b'), 4);
      expect(e.dataInt('c'), isNull);
      expect(e.dataInt('d'), isNull);
      expect(e.dataInt('missing'), isNull);
    });

    test('a single string in errors becomes a one-item list', () {
      final e = ApiException.fromJson({
        'status': false,
        'message': 'x',
        'error_code': 'validation_failed',
        'errors': {'phone': 'Invalid.'},
      });
      expect(e.errors['phone'], ['Invalid.']);
    });

    test('a raw JSON string body is decoded', () {
      final e = ApiException.fromResponse(
        statusCode: 409,
        body: jsonEncode({
          'status': false,
          'message': 'CliQ is for Jordan only.',
          'error_code': 'cliq_jordan_only',
        }),
      );
      expect(e.errorCode, 'cliq_jordan_only');
      expect(e.message, 'CliQ is for Jordan only.');
    });
  });

  group('unknown error_code', () {
    test('is kept as-is', () {
      final e = ApiException.fromResponse(
        statusCode: 409,
        body: {
          'status': false,
          'message': 'Something new.',
          'error_code': 'some_future_code',
          'data': {'x': 1},
        },
      );
      expect(e.errorCode, 'some_future_code');
      expect(e.message, 'Something new.');
      expect(e.data, {'x': 1});
    });
  });

  group('non-JSON responses map to server_error', () {
    for (final (label, body) in [
      ('an HTML page', '<html><body>502 Bad Gateway</body></html>'),
      ('plain text', 'Internal Server Error'),
      ('an empty string', ''),
      ('null', null),
      ('a JSON array', '[1, 2]'),
      ('a JSON number', '42'),
    ]) {
      test(label, () {
        final e = ApiException.fromResponse(statusCode: 502, body: body);
        expect(e.errorCode, ApiErrorCode.serverError);
        expect(e.statusCode, 502);
        expect(e.message, isNull);
        expect(e.errors, isEmpty);
        expect(e.data, isNull);
      });
    }
  });

  group('JSON without error_code', () {
    test('gets the code for its HTTP status', () {
      for (final (status, code) in [
        (401, ApiErrorCode.unauthenticated),
        (404, ApiErrorCode.notFound),
        (422, ApiErrorCode.validationFailed),
        (426, ApiErrorCode.updateRequired),
        (429, ApiErrorCode.tooManyRequests),
        (503, ApiErrorCode.maintenance),
        (500, ApiErrorCode.serverError),
        (null, ApiErrorCode.serverError),
      ]) {
        final e = ApiException.fromResponse(
          statusCode: status,
          body: {'message': 'Server Error'},
        );
        expect(e.errorCode, code, reason: 'HTTP $status');
        expect(e.message, 'Server Error');
      }
    });
  });

  test('toString includes the status, code and message', () {
    final e = ApiException.fromJson({
      'status': false,
      'message': 'Nope.',
      'error_code': 'not_found',
    }, statusCode: 404);
    expect(e.toString(), 'ApiException(404 not_found: Nope.)');
  });
}
