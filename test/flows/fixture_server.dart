// A stand-in for the backend for the flows that need the real Dio stack
// (the session interceptor, offline errors): answers each request from the
// API.md fixtures in `assets/mock_api/`, through a mocked Dio adapter.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';

import '../mock_api/fixture_files.dart';

/// What the server answers: a fixture name, `errors/<code>` for an error
/// fixture, or `offline` for no response at all.
typedef Route = String;

const Route offline = 'offline';

class FixtureServer implements HttpClientAdapter {
  FixtureServer(this.routes, {Map<String, Object>? bodies})
    : bodies = bodies ?? {};

  /// `METHOD /path` (without the `/api/v1/mobile` base) → answer.
  final Map<String, Route> routes;

  /// `METHOD /path` → a 200 body of its own, for a response no fixture
  /// has. Wins over [routes].
  final Map<String, Object> bodies;

  /// Every request, as `METHOD /path`.
  final List<String> requests = [];

  /// The token each request carried, or `null`.
  final List<String?> tokens = [];

  static const String basePath = '/api/v1/mobile';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst(basePath, '');
    final key = '${options.method} $path';
    requests.add(key);
    final auth = options.headers['Authorization'] as String?;
    tokens.add(auth?.replaceFirst('Bearer ', ''));

    if (bodies[key] case final body?) {
      return ResponseBody.fromString(
        jsonEncode(body),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final route = routes[key];
    if (route == null) throw StateError('FixtureServer: no route for $key');
    if (route == offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    final int status;
    final Object? body;
    if (route.startsWith('errors/')) {
      final json = readFixture('$route.json') as Map<String, dynamic>;
      status = json['http_status'] as int;
      body = json['body'];
    } else {
      status = 200;
      body = readFixture(route);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  /// A Dio client on this server, outside the app's providers (for the
  /// app-config repository, which the test app takes as an argument).
  Dio standaloneDio() => createApiDio(
    baseUrl: 'https://api.test$basePath',
    clientInfo: const ClientInfo(
      platform: 'android',
      appVersion: '1.0.0',
      deviceModel: 'Pixel 8',
    ),
    languageCode: () => 'ar',
    token: () => null,
    onSignedOut: (_, _) {},
    onUpdateRequired: () {},
    adapter: this,
  );

  /// Runs the app's real (Dio) repositories against this server, wired to
  /// the session as `dioProvider` wires them.
  List<Override> get overrides => [
    apiModeProvider.overrideWithValue(ApiMode.real),
    dioProvider.overrideWith((ref) {
      final dio = createApiDio(
        baseUrl: 'https://api.test$basePath',
        clientInfo: ref.watch(clientInfoProvider),
        languageCode: () => ref.read(apiLanguageCodeProvider),
        token: () => ref.read(apiTokenProvider),
        onSignedOut: (reason, message) =>
            ref.read(onSignedOutProvider)(reason, message),
        onUpdateRequired: () => ref.read(onUpdateRequiredProvider)(),
        adapter: this,
      );
      ref.onDispose(dio.close);
      return dio;
    }),
  ];
}
