// T-6.2: the mock push-token repository (the Dio one is in
// test/contract/push_tokens_contract_test.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/features/notifications/data/push_tokens_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late User user;
  User? signedIn;

  setUpAll(() async {
    MockDelay.duration = Duration.zero;
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  MockPushTokensRepository repo() =>
      MockPushTokensRepository(MockFixtures(), signedInUser: () => signedIn);

  const valid = PushTokenRegistration(
    token: 'fcm-token',
    platform: 'android',
    locale: 'ar',
    appVersion: '1.1.0',
  );

  test('sends the four fields of §5.5', () {
    expect(valid.toJson(), {
      'token': 'fcm-token',
      'platform': 'android',
      'locale': 'ar',
      'app_version': '1.1.0',
    });
  });

  test('register and remove succeed signed in, and are recorded', () async {
    signedIn = user;
    final r = repo();
    await r.register(valid);
    await r.remove();
    expect(r.calls, [valid, 'remove']);
    expect(r.registrations, [valid]);
  });

  test('signed out → 401', () async {
    signedIn = null;
    final r = repo();
    await expectLater(
      r.register(valid),
      throwsA(
        isA<ApiException>().having(
          (e) => e.errorCode,
          'code',
          ApiErrorCode.unauthenticated,
        ),
      ),
    );
    await expectLater(r.remove(), throwsA(isA<ApiException>()));
  });

  for (final (name, bad) in [
    (
      'an empty token',
      const PushTokenRegistration(
        token: '',
        platform: 'android',
        locale: 'ar',
        appVersion: '1.1.0',
      ),
    ),
    (
      'an unknown platform',
      const PushTokenRegistration(
        token: 't',
        platform: 'web',
        locale: 'ar',
        appVersion: '1.1.0',
      ),
    ),
    (
      'an unknown locale',
      const PushTokenRegistration(
        token: 't',
        platform: 'ios',
        locale: 'fr',
        appVersion: '1.1.0',
      ),
    ),
  ]) {
    test('$name → 422 validation_failed', () async {
      signedIn = user;
      await expectLater(
        repo().register(bad),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 422)),
      );
    });
  }
}
