import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/network/interceptors/server_error_report_interceptor.dart';

import '../network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

void main() {
  late FakeAdapter adapter;
  late List<(ApiServerFailure, StackTrace)> reported;

  Dio dio({bool reporting = true}) => createApiDio(
    baseUrl: 'https://api.test/api/v1/mobile',
    clientInfo: testClient,
    languageCode: () => 'ar',
    token: () => '7|secret-token',
    onSignedOut: (_, _) {},
    onUpdateRequired: () {},
    onServerError: reporting ? (f, s) => reported.add((f, s)) : null,
    adapter: adapter,
  );

  setUp(() {
    adapter = FakeAdapter();
    reported = [];
  });

  Future<void> call(Dio dio, String path) async {
    try {
      await dio.get<Object?>(path);
    } on DioException {
      // Expected.
    }
  }

  test('a 5xx is reported with the path template, status and code', () async {
    adapter.reply(500, errorBody('server_error'));
    await call(dio(), '/orders/12345/usage?iccid=8996201234567890123');

    final (failure, stack) = reported.single;
    expect(failure.method, 'GET');
    expect(failure.path, '/orders/:id/usage');
    expect(failure.statusCode, 500);
    expect(failure.errorCode, 'server_error');
    expect(failure.toString(), isNot(contains('8996201234567890123')));
    expect(failure.toString(), isNot(contains('secret-token')));
    // Where the request was made, so each endpoint is its own issue.
    expect(stack.toString(), contains('server_error_report_test.dart'));
  });

  test('503 maintenance is not reported, with or without its code', () async {
    adapter
      ..reply(503, errorBody('maintenance'))
      // Laravel's own maintenance answer.
      ..reply(503, {'message': 'Service Unavailable'});
    final client = dio();
    await call(client, '/home');
    await call(client, '/orders/12345');
    expect(reported, isEmpty);
  });

  test('other 5xx stay reported: other 503s, an HTML 502, a 504', () async {
    adapter
      ..reply(503, errorBody('currency_unavailable'))
      ..reply(503, '<html>No server is available</html>')
      ..reply(502, '<html>Bad gateway</html>')
      ..reply(504, errorBody('server_error'));
    final client = dio();
    await call(client, '/orders');
    for (var i = 0; i < 3; i++) {
      await call(client, '/home');
    }

    expect(reported.map((r) => r.$1.statusCode), [503, 503, 502, 504]);
    expect(reported.map((r) => r.$1.errorCode), [
      'currency_unavailable',
      'server_error',
      'server_error',
      'server_error',
    ]);
  });

  test('4xx answers and network failures are not reported', () async {
    adapter
      ..reply(422, errorBody('validation_failed'))
      ..reply(404, errorBody('not_found'))
      ..reply(429, errorBody('too_many_requests'))
      ..fail(DioExceptionType.connectionTimeout);
    final client = dio();
    for (var i = 0; i < 4; i++) {
      await call(client, '/auth/login');
    }
    expect(reported, isEmpty);
  });

  test('without onServerError nothing is reported', () async {
    adapter.reply(500, errorBody('server_error'));
    await call(dio(reporting: false), '/home');
    expect(reported, isEmpty);
  });

  test('apiPathTemplate hides ids and long segments', () {
    expect(apiPathTemplate('/destinations/turkey'), '/destinations/turkey');
    expect(apiPathTemplate('/orders/42'), '/orders/:id');
    expect(
      apiPathTemplate('/esims/abcdefghijklmnopqrstuvwxyzab/qr'),
      '/esims/:id/qr',
    );
    expect(apiPathTemplate('/search?q=omar'), '/search');
  });
}
