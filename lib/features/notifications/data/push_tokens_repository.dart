// This device's push token on the server (API.md §5.5, §5.6; TASKS T-6.2).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';

/// What `POST /push-tokens` sends.
class PushTokenRegistration {
  const PushTokenRegistration({
    required this.token,
    required this.platform,
    required this.locale,
    required this.appVersion,
  });

  /// The FCM registration token.
  final String token;

  /// `ios` or `android`.
  final String platform;

  /// `ar` or `en`: the language of the pushes to this device.
  final String locale;

  /// Semver, for example `1.1.0`.
  final String appVersion;

  Map<String, dynamic> toJson() => {
    'token': token,
    'platform': platform,
    'locale': locale,
    'app_version': appVersion,
  };

  @override
  bool operator ==(Object other) =>
      other is PushTokenRegistration &&
      other.token == token &&
      other.platform == platform &&
      other.locale == locale &&
      other.appVersion == appVersion;

  @override
  int get hashCode => Object.hash(token, platform, locale, appVersion);

  @override
  String toString() =>
      'PushTokenRegistration($platform, $locale, $appVersion, '
      '${token.length > 8 ? '${token.substring(0, 8)}…' : token})';
}

/// The signed-in device's push registration (both 🔒). Every method throws
/// `ApiException` when the request fails.
abstract class PushTokensRepository {
  /// `POST /push-tokens`: an upsert, safe to repeat.
  ///
  /// Errors: 422 `validation_failed`.
  Future<void> register(PushTokenRegistration registration);

  /// `DELETE /push-tokens`. Succeeds when there was nothing to remove.
  Future<void> remove();
}

/// Answers `empty_ok.json`, after the same checks as the server's request
/// rules, and records every call in [calls] (for tests and debugging):
/// a [PushTokenRegistration] for a register, `'remove'` for a remove.
class MockPushTokensRepository implements PushTokensRepository {
  MockPushTokensRepository(this._fixtures, {User? Function()? signedInUser})
    : _signedInUser = signedInUser ?? (() => null);

  final MockFixtures _fixtures;
  final User? Function() _signedInUser;

  /// Every call, in order.
  final List<Object> calls = [];

  /// The registrations sent so far.
  List<PushTokenRegistration> get registrations =>
      calls.whereType<PushTokenRegistration>().toList();

  @override
  Future<void> register(PushTokenRegistration registration) async {
    calls.add(registration);
    await _signedIn();
    if (registration.token.isEmpty || registration.token.length > 4096) {
      await _fixtures.failField('token', 'رمز الإشعارات مش صحيح.');
    }
    if (registration.platform != 'ios' && registration.platform != 'android') {
      await _fixtures.failField('platform', 'المنصة مش مدعومة.');
    }
    if (registration.locale != 'ar' && registration.locale != 'en') {
      await _fixtures.failField('locale', 'اللغة مش مدعومة.');
    }
    await _fixtures.data('empty_ok.json', (_) => null);
  }

  @override
  Future<void> remove() async {
    calls.add('remove');
    await _signedIn();
    await _fixtures.data('empty_ok.json', (_) => null);
  }

  Future<void> _signedIn() async {
    if (_signedInUser() == null) {
      await _fixtures.fail(ApiErrorCode.unauthenticated);
    }
  }
}

/// Calls the API.
class DioPushTokensRepository implements PushTokensRepository {
  DioPushTokensRepository(this._dio);

  final Dio _dio;

  @override
  Future<void> register(PushTokenRegistration registration) =>
      _send('POST', registration.toJson());

  @override
  Future<void> remove() => _send('DELETE', null);

  Future<void> _send(String method, Map<String, dynamic>? body) async {
    try {
      final response = await _dio.request<Object?>(
        '/push-tokens',
        data: body,
        options: Options(method: method),
      );
      ApiResponse.parse(
        response.data,
        (_) => null,
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [PushTokensRepository] for the current [ApiMode].
final pushTokensRepositoryProvider = Provider<PushTokensRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockPushTokensRepository(
      ref.watch(mockFixturesProvider),
      signedInUser: () => ref.read(sessionProvider).user,
    ),
    ApiMode.real => DioPushTokensRepository(ref.watch(dioProvider)),
  };
});
