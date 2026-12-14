// The `Authorization: Bearer <token>` header (API.md §1.1, §1.6).

import 'package:dio/dio.dart';

/// Adds `Authorization: Bearer <token>` when there's a token.
///
/// The token is read on every request, so sign-in and sign-out apply to the
/// next call. A request that already has an `Authorization` header keeps it.
class AuthTokenInterceptor extends Interceptor {
  AuthTokenInterceptor({required this.token});

  /// The current token, or `null` for a guest. Opaque: never parsed.
  final String? Function() token;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final value = token();
    if (value != null &&
        value.isNotEmpty &&
        !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = bearer(value);
    }
    handler.next(options);
  }

  /// The header value for [token].
  static String bearer(String token) => 'Bearer $token';
}
