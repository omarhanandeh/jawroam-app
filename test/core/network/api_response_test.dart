import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/models/user.dart';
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

  group('unexpected data is reported', () {
    late List<(UnexpectedApiData, StackTrace)> reported;

    setUp(() {
      reported = [];
      ApiResponse.onUnexpectedData = (e, s) => reported.add((e, s));
      addTearDown(() => ApiResponse.onUnexpectedData = null);
    });

    Matcher serverError() => throwsA(
      isA<ApiException>().having(
        (e) => e.errorCode,
        'errorCode',
        ApiErrorCode.serverError,
      ),
    );

    test('a body that is not JSON', () {
      expect(() => ApiResponse.parse('<html>', identity), serverError());
      expect(reported.single.$1.problem, 'body is not a JSON object');
    });

    test('data that is not an object', () {
      expect(
        () => ApiResponse.parse({'status': true, 'data': []}, identity),
        serverError(),
      );
      expect(reported.single.$1.problem, 'data is not an object');
    });

    test("a FormatException, without its message (it quotes the JSON)", () {
      expect(
        () => ApiResponse.parse({
          'status': true,
          'data': {'name': 'Omar Hasan', 'phone': '', 'id': 5},
        }, User.fromJson),
        serverError(),
      );
      final (error, stack) = reported.single;
      expect(error.problem, 'FormatException in data parser');
      expect(error.toString(), isNot(contains('Omar')));
      expect(stack.toString(), contains('user.dart'));
    });

    test('a TypeError from a cast is now a server_error too', () {
      expect(
        () => ApiResponse.parse({
          'status': true,
          'data': {'count': 'three'},
        }, (d) => d['count'] as int),
        serverError(),
      );
      expect(
        reported.single.$1.problem,
        startsWith('TypeError in data parser'),
      );
    });

    test('an error envelope is not reported', () {
      expect(
        () => ApiResponse.parse({
          'status': false,
          'error_code': 'validation_failed',
        }, identity),
        throwsA(isA<ApiException>()),
      );
      expect(reported, isEmpty);
    });

    test('nothing is reported without a hook (mock mode, tests)', () {
      ApiResponse.onUnexpectedData = null;
      expect(() => ApiResponse.parse('<html>', identity), serverError());
    });
  });
}
