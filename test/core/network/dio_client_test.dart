import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/network/interceptors/logging_interceptor.dart';
import 'package:jawroam_app/core/storage/device_id.dart';

/// Answers every request with the next queued reply and records the request.
class FakeAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final List<Object> _replies = [];

  /// Runs while the request is in flight.
  void Function()? onFetch;

  /// Queues a JSON (or raw string) reply, with extra response [headers]
  /// such as `ETag`.
  void reply(
    int status,
    Object body, {
    Map<String, List<String>> headers = const {},
  }) => _replies.add((status, body, headers));

  /// Queues a transport failure (no response).
  void fail(DioExceptionType type) => _replies.add(type);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    onFetch?.call();
    final next = _replies.removeAt(0);
    if (next is DioExceptionType) {
      throw DioException(requestOptions: options, type: next);
    }
    final (status, body, extra) =
        next as (int, Object, Map<String, List<String>>);
    final text = body is String ? body : jsonEncode(body);
    return ResponseBody.fromString(
      text,
      status,
      headers: {
        if (text.isNotEmpty)
          Headers.contentTypeHeader: [
            body is String ? 'text/html' : Headers.jsonContentType,
          ],
        ...extra,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> errorBody(String code, {String? message}) => {
  'status': false,
  'message': message ?? 'Error',
  'error_code': code,
};

const testClient = ClientInfo(
  platform: 'ios',
  appVersion: '1.2.3',
  deviceModel: 'iPhone15,2',
);

void main() {
  late FakeAdapter adapter;
  late String language;
  late String? token;
  late List<(SignedOutReason, String?)> signedOut;
  late int updateRequired;
  late Dio dio;

  setUp(() {
    adapter = FakeAdapter();
    language = 'ar';
    token = null;
    signedOut = [];
    updateRequired = 0;
    dio = createApiDio(
      baseUrl: 'https://api.test/api/v1/mobile',
      clientInfo: testClient,
      languageCode: () => language,
      token: () => token,
      onSignedOut: (reason, message) => signedOut.add((reason, message)),
      onUpdateRequired: () => updateRequired++,
      adapter: adapter,
    );
  });

  Future<ApiException> expectApiError(Future<Object?> call) async {
    try {
      await call;
    } on DioException catch (e) {
      expect(e.error, isA<ApiException>());
      return e.apiException;
    }
    fail('expected a DioException');
  }

  group('headers', () {
    test('client headers on every request', () async {
      adapter.reply(200, {'status': true, 'message': 'OK', 'data': {}});
      await dio.get<Object?>('/home');

      final headers = adapter.requests.single.headers;
      expect(headers['Accept'], 'application/json');
      expect(headers['Accept-Language'], 'ar');
      expect(headers['X-Platform'], 'ios');
      expect(headers['X-App-Version'], '1.2.3');
      expect(headers['X-Device-Model'], 'iPhone15,2');
      expect(headers.containsKey('Authorization'), isFalse);
      expect(
        adapter.requests.single.uri.toString(),
        'https://api.test/api/v1/mobile/home',
      );
    });

    test('Accept-Language follows the locale getter', () async {
      adapter
        ..reply(200, {'status': true, 'data': {}})
        ..reply(200, {'status': true, 'data': {}});
      await dio.get<Object?>('/home');
      language = 'en';
      await dio.get<Object?>('/home');

      expect(adapter.requests[0].headers['Accept-Language'], 'ar');
      expect(adapter.requests[1].headers['Accept-Language'], 'en');
    });

    test('no X-Device-Model when the model is unknown', () async {
      final noModel = createApiDio(
        baseUrl: 'https://api.test',
        clientInfo: const ClientInfo(platform: 'android', appVersion: '1.0.0'),
        languageCode: () => 'ar',
        token: () => null,
        onSignedOut: (_, _) {},
        onUpdateRequired: () {},
        adapter: adapter,
      );
      adapter.reply(200, {'status': true, 'data': {}});
      await noModel.get<Object?>('/home');

      final headers = adapter.requests.single.headers;
      expect(headers['X-Platform'], 'android');
      expect(headers.containsKey('X-Device-Model'), isFalse);
    });

    test('X-Device-Id on every request, left out when unknown', () async {
      String? id = 'b4f0c1de-0000-4000-8000-000000000001';
      final withId = createApiDio(
        baseUrl: 'https://api.test',
        clientInfo: testClient,
        languageCode: () => 'ar',
        token: () => null,
        onSignedOut: (_, _) {},
        onUpdateRequired: () {},
        deviceId: () async => id,
        adapter: adapter,
      );
      for (var i = 0; i < 3; i++) {
        adapter.reply(200, {'status': true, 'data': {}});
      }
      await withId.get<Object?>('/home');
      await withId.post<Object?>('/auth/login');
      id = null;
      await withId.get<Object?>('/home');

      expect(
        [for (final r in adapter.requests) r.headers['X-Device-Id']],
        [
          'b4f0c1de-0000-4000-8000-000000000001',
          'b4f0c1de-0000-4000-8000-000000000001',
          null,
        ],
      );
      expect(adapter.requests.last.headers.containsKey('X-Device-Id'), isFalse);
    });

    test('Bearer token when there is one', () async {
      token = '12|abc';
      adapter.reply(200, {'status': true, 'data': {}});
      await dio.get<Object?>('/auth/me');

      expect(adapter.requests.single.headers['Authorization'], 'Bearer 12|abc');
    });
  });

  group('error mapping', () {
    test('error envelope', () async {
      adapter.reply(409, {
        'status': false,
        'message': 'CliQ is for Jordan only',
        'error_code': 'cliq_jordan_only',
        'errors': null,
        'data': null,
      });
      final e = await expectApiError(dio.post<Object?>('/orders'));
      expect(e.statusCode, 409);
      expect(e.errorCode, 'cliq_jordan_only');
      expect(e.message, 'CliQ is for Jordan only');
    });

    test('validation errors and data', () async {
      adapter.reply(422, {
        'status': false,
        'message': 'Invalid',
        'error_code': 'validation_failed',
        'errors': {
          'phone': ['Bad phone'],
        },
      });
      var e = await expectApiError(dio.post<Object?>('/auth/register'));
      expect(e.errorCode, ApiErrorCode.validationFailed);
      expect(e.fieldError('phone'), 'Bad phone');

      adapter.reply(429, {
        'status': false,
        'message': 'Slow down',
        'error_code': 'too_many_requests',
        'data': {'retry_after': 30},
      });
      e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.retryAfter, 30);
    });

    test('a non-JSON body is server_error', () async {
      adapter.reply(502, '<html>Bad Gateway</html>');
      final e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.statusCode, 502);
      expect(e.errorCode, ApiErrorCode.serverError);
      expect(e.message, isNull);
    });

    test('a JSON error without error_code gets one from the status', () async {
      adapter.reply(503, {'status': false, 'message': 'Down'});
      final e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.errorCode, ApiErrorCode.maintenance);
    });

    test('no response is network_error', () async {
      adapter.fail(DioExceptionType.connectionTimeout);
      var e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.statusCode, isNull);
      expect(e.errorCode, ApiErrorCode.networkError);

      adapter.fail(DioExceptionType.connectionError);
      e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.errorCode, ApiErrorCode.networkError);
    });

    test('a cancelled request is cancelled', () async {
      adapter.fail(DioExceptionType.cancel);
      final e = await expectApiError(dio.get<Object?>('/home'));
      expect(e.errorCode, ApiErrorCode.cancelled);
    });
  });

  group('session expiry', () {
    test('401 unauthenticated with the current token', () async {
      token = '1|t';
      adapter.reply(401, errorBody('unauthenticated', message: 'Expired'));
      final e = await expectApiError(dio.get<Object?>('/esims'));

      expect(e.errorCode, ApiErrorCode.unauthenticated);
      expect(signedOut, [(SignedOutReason.sessionExpired, 'Expired')]);
      expect(updateRequired, 0);
    });

    test('403 account_suspended with the current token', () async {
      token = '1|t';
      adapter.reply(403, errorBody('account_suspended', message: 'Suspended'));
      final e = await expectApiError(dio.get<Object?>('/esims'));

      expect(e.errorCode, ApiErrorCode.accountSuspended);
      expect(signedOut, [(SignedOutReason.suspended, 'Suspended')]);
    });

    test('not called without a token (login refused)', () async {
      adapter
        ..reply(403, errorBody('account_suspended'))
        ..reply(401, errorBody('invalid_credentials'));
      await expectApiError(dio.post<Object?>('/auth/login'));
      await expectApiError(dio.post<Object?>('/auth/login'));

      expect(signedOut, isEmpty);
    });

    test('not called for other 401 codes', () async {
      token = '1|t';
      adapter.reply(401, errorBody('invalid_credentials'));
      await expectApiError(dio.get<Object?>('/esims'));

      expect(signedOut, isEmpty);
    });

    test('not called when the token changed since the request', () async {
      token = 'old';
      adapter
        ..reply(401, errorBody('unauthenticated'))
        ..onFetch = () => token = 'new';
      await expectApiError(dio.get<Object?>('/esims'));

      expect(adapter.requests.single.headers['Authorization'], 'Bearer old');

      expect(signedOut, isEmpty);
    });
  });

  group('update required', () {
    test('426 update_required calls the callback', () async {
      adapter.reply(426, errorBody('update_required'));
      final e = await expectApiError(dio.get<Object?>('/home'));

      expect(e.errorCode, ApiErrorCode.updateRequired);
      expect(updateRequired, 1);
      expect(signedOut, isEmpty);
    });

    test('other errors do not', () async {
      adapter.reply(500, errorBody('server_error'));
      await expectApiError(dio.get<Object?>('/home'));

      expect(updateRequired, 0);
    });
  });

  group('logging', () {
    test('logs method, path, status and code, never headers', () async {
      final lines = <String>[];
      dio.interceptors.add(LoggingInterceptor(log: lines.add));
      token = 'secret-token';
      adapter
        ..reply(200, {'status': true, 'data': {}})
        ..reply(404, errorBody('order_not_found'));
      await dio.get<Object?>('/esims');
      await expectApiError(dio.get<Object?>('/esims/9'));

      expect(lines, hasLength(2));
      expect(lines[0], startsWith('[api] GET /api/v1/mobile/esims → 200'));
      expect(
        lines[1],
        startsWith('[api] GET /api/v1/mobile/esims/9 → 404 order_not_found'),
      );
      expect(lines.join(), isNot(contains('secret-token')));
    });
  });

  group('dioProvider', () {
    test('builds from the providers', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig.fromValues(
              useMockApi: 'false',
              apiBaseUrl: 'https://api.test',
            ),
          ),
          clientInfoProvider.overrideWithValue(testClient),
          apiLanguageCodeProvider.overrideWithValue('en'),
          apiTokenProvider.overrideWithValue('7|x'),
          onSignedOutProvider.overrideWithValue(
            (reason, message) => signedOut.add((reason, message)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final providerDio = container.read(dioProvider)
        ..httpClientAdapter = adapter;
      adapter.reply(401, errorBody('unauthenticated'));
      await expectApiError(providerDio.get<Object?>('/auth/me'));

      final request = adapter.requests.single;
      expect(request.uri.toString(), 'https://api.test/api/v1/mobile/auth/me');
      expect(request.headers['Accept-Language'], 'en');
      expect(request.headers['Authorization'], 'Bearer 7|x');
      expect(
        request.headers['X-Device-Id'],
        allOf(isNotNull, await container.read(deviceIdStoreProvider).read()),
      );
      expect(signedOut, [(SignedOutReason.sessionExpired, 'Error')]);
    });

    test('throws without API_BASE_URL', () {
      final container = ProviderContainer(
        overrides: [clientInfoProvider.overrideWithValue(testClient)],
      );
      addTearDown(container.dispose);
      expect(() => container.read(dioProvider), throwsA(anything));
    });
  });
}
