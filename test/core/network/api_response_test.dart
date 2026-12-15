import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/api_response.dart';

void main() {
  Map<String, dynamic> identity(Map<String, dynamic> data) => data;

  group('success envelope', () {
    test('parses data with the given parser and keeps the message', () {
      final response = ApiResponse.parse({
        'status': true,
        'message': 'OK',
        'data': {'name': 'Turkey', 'count': 3},
      }, (data) => '${data['name']}:${data['count']}');
      expect(response.data, 'Turkey:3');
      expect(response.message, 'OK');
    });

    test('accepts a raw JSON string body', () {
      final response = ApiResponse.parse(
        jsonEncode({
          'status': true,
          'message': 'OK',
          'data': {'a': 1},
        }),
        identity,
      );
      expect(response.data, {'a': 1});
    });

    test('missing or null data is read as an empty object', () {
      expect(ApiResponse.parse({'status': true}, identity).data, isEmpty);
      expect(
        ApiResponse.parse({'status': true, 'data': null}, identity).data,
        isEmpty,
      );
    });

    test('an empty message is null', () {
      final response = ApiResponse.parse({
        'status': true,
        'message': '',
        'data': {},
      }, identity);
      expect(response.message, isNull);
    });
  });

  group('errors', () {
    test('status false throws the error envelope', () {
      expect(
        () => ApiResponse.parse(
          {
            'status': false,
            'message': 'Not found.',
            'error_code': 'destination_not_found',
          },
          identity,
          statusCode: 404,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'errorCode', 'destination_not_found')
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Not found.'),
        ),
      );
    });

    test('a missing status counts as an error', () {
      expect(
        () => ApiResponse.parse({'data': {}}, identity, statusCode: 500),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            ApiErrorCode.serverError,
          ),
        ),
      );
    });

    test('a non-JSON body throws server_error', () {
      expect(
        () => ApiResponse.parse('<html>oops</html>', identity, statusCode: 200),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'errorCode', ApiErrorCode.serverError)
              .having((e) => e.statusCode, 'statusCode', 200)
              .having((e) => e.message, 'message', isNull),
        ),
      );
    });

    test('data as a bare array throws server_error', () {
      expect(
        () => ApiResponse.parse({
          'status': true,
          'data': [1, 2],
        }, identity),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            ApiErrorCode.serverError,
          ),
        ),
      );
    });

    test('data the parser rejects throws server_error', () {
      expect(
        () => ApiResponse.parse(
          {'status': true, 'data': <String, dynamic>{}},
          (_) => throw const FormatException('bad'),
          statusCode: 200,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'errorCode', ApiErrorCode.serverError)
              .having((e) => e.statusCode, 'statusCode', 200),
        ),
      );
    });
  });
}
