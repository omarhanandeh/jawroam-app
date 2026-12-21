// Which [PushService] the app uses (TASKS T-6.3).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/api_mode_provider.dart';
import 'device_push_service.dart';
import 'firebase_push_messaging.dart';
import 'firebase_setup.dart';
import 'push_service.dart';

/// Mock mode: [MockPushService], with no Firebase at all. Real API:
/// [DevicePushService] with FCM, once `main()` has started Firebase
/// ([firebaseReadyProvider]); if it couldn't, there's no FCM and so no push.
final pushServiceProvider = Provider<PushService>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockPushService(),
    ApiMode.real => DevicePushService(
      ref.watch(firebaseReadyProvider)
          ? FirebasePushMessaging()
          : const UnconfiguredPushMessaging(),
    ),
  };
});
