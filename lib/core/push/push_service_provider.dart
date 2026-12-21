// Which [PushService] the app uses (TASKS T-6.3).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/api_mode_provider.dart';
import 'device_push_service.dart';
import 'push_service.dart';

/// Mock mode: [MockPushService], with no Firebase at all. Real API:
/// [DevicePushService].
///
/// WAITING FOR THE FIREBASE FILES (T-6.1). Once `flutterfire configure` has
/// written `lib/firebase_options.dart` (and the two native files are in
/// place), `main()` calls
/// `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
/// in real-API builds only, and this passes `FirebasePushMessaging()`
/// instead of `UnconfiguredPushMessaging()`.
final pushServiceProvider = Provider<PushService>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockPushService(),
    ApiMode.real => DevicePushService(const UnconfiguredPushMessaging()),
  };
});
