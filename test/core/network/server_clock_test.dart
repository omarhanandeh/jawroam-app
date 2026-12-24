import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/network/server_clock.dart';

import 'dio_client_test.dart' show FakeAdapter, errorBody, testClient;

void main() {
  final phone = DateTime.utc(2026, 12, 24, 13);

  test('before any answer it is the phone’s clock', () {
    withClock(Clock.fixed(phone), () {
      final serverClock = ServerClock();
      expect(serverClock.synced, isFalse);
      expect(serverClock.now(), phone);
    });
  });

  test('after sync it follows the server, whatever the phone says', () {
    withClock(Clock.fixed(phone), () {
      final serverClock = ServerClock()..sync(DateTime.utc(2026, 12, 24, 12));
      expect(serverClock.synced, isTrue);
      expect(serverClock.offset, const Duration(hours: -1));
      expect(serverClock.now(), DateTime.utc(2026, 12, 24, 12));
    });
    // The phone moves on 5 minutes: so does the server's time.
    final serverClock = withClock(
      Clock.fixed(phone),
      () => ServerClock()..sync(DateTime.utc(2026, 12, 24, 12)),
    );
    withClock(Clock.fixed(phone.add(const Duration(minutes: 5))), () {
      expect(serverClock.now(), DateTime.utc(2026, 12, 24, 12, 5));
    });
  });

  group('the API client', () {
    late FakeAdapter adapter;
    late List<DateTime> times;
    late Dio dio;

    setUp(() {
      adapter = FakeAdapter();
      times = [];
      dio = createApiDio(
        baseUrl: 'https://api.test/api/v1/mobile',
        clientInfo: testClient,
        languageCode: () => 'ar',
        token: () => null,
        onSignedOut: (_, _) {},
        onUpdateRequired: () {},
        onServerTime: times.add,
        adapter: adapter,
      );
    });

    const date = {
      'date': ['Thu, 24 Dec 2026 12:00:00 GMT'],
    };

    test('reads Date from a success', () async {
      adapter.reply(200, {'status': true, 'data': {}}, headers: date);
      await dio.get<Object?>('/home');
      expect(times, [DateTime.utc(2026, 12, 24, 12)]);
    });

    test('reads Date from an error answer', () async {
      adapter.reply(429, errorBody('cliq_daily_limit'), headers: date);
      await expectLater(dio.post<Object?>('/orders'), throwsA(anything));
      expect(times, [DateTime.utc(2026, 12, 24, 12)]);
    });

    test('ignores a missing or unreadable Date, and no answer', () async {
      adapter.reply(200, {'status': true, 'data': {}});
      await dio.get<Object?>('/home');
      adapter.reply(
        200,
        {'status': true, 'data': {}},
        headers: {
          'date': ['yesterday'],
        },
      );
      await dio.get<Object?>('/home');
      adapter.fail(DioExceptionType.connectionTimeout);
      await expectLater(dio.get<Object?>('/home'), throwsA(anything));
      expect(times, isEmpty);
    });
  });
}
