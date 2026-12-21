import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/network/dio_provider.dart';
import 'core/storage/prefs.dart';
import 'core/utils/device_info.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (clientInfo, prefs) = await (
    loadClientInfo(),
    SharedPreferences.getInstance(),
  ).wait;
  // WAITING FOR THE FIREBASE FILES (T-6.1): in real-API builds only
  // (`!AppConfig.useMockApi`), call
  // `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);`
  // here, then switch pushServiceProvider to FirebasePushMessaging()
  // (lib/core/push/push_service_provider.dart). Mock builds and tests never
  // touch Firebase.
  runApp(
    ProviderScope(
      overrides: [
        clientInfoProvider.overrideWithValue(clientInfo),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const JawroamApp(),
    ),
  );
}
