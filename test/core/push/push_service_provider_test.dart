// Which push service the app uses (T-6.1, T-6.3): mock mode and tests
// never touch Firebase.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/push/device_push_service.dart';
import 'package:jawroam_app/core/push/firebase_setup.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';

void main() {
  PushService serviceFor(ApiMode mode) {
    final container = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(mode)],
    );
    addTearDown(container.dispose);
    return container.read(pushServiceProvider);
  }

  test('Firebase is not started unless main() says so', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(firebaseReadyProvider), isFalse);
  });

  test('mock mode: the mock service, no Firebase', () {
    expect(serviceFor(ApiMode.mock), isA<MockPushService>());
  });

  test('real API without Firebase started: no FCM, so no push', () {
    final service = serviceFor(ApiMode.real);
    expect(service, isA<DevicePushService>());
    expect(
      (service as DevicePushService).messaging,
      isA<UnconfiguredPushMessaging>(),
    );
  });
}
