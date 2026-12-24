import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/brand/brand_assets.dart';
import 'core/config/api_mode_provider.dart';
import 'core/config/app_config.dart';
import 'core/config/release_guard.dart';
import 'core/diagnostics/crash_reporter.dart';
import 'core/diagnostics/firebase_crash_reporter.dart';
import 'core/network/api_response.dart';
import 'core/network/dio_provider.dart';
import 'core/push/firebase_setup.dart';
import 'core/storage/prefs.dart';
import 'core/utils/device_info.dart';
import 'core/utils/orientation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only, as the manifest and Info.plist say.
  unawaited(lockPortrait());
  // A release build made without the real API's --dart-define values stops
  // here, with the reason on screen and in the log.
  if (kReleaseMode) {
    final problem = AppConfig.fromEnvironment().releaseProblem();
    if (problem != null) {
      debugPrint('Jawroam: $problem');
      runApp(ReleaseConfigErrorApp(message: problem));
      return;
    }
  }
  // The splash SVGs are decoded before the first frame, so Splash starts
  // with the native splash's symbol in place (no blank frame between them).
  final (clientInfo, prefs, _) = await (
    loadClientInfo(),
    SharedPreferences.getInstance(),
    BrandPictures.preload(),
  ).wait;
  final overrides = [
    clientInfoProvider.overrideWithValue(clientInfo),
    sharedPreferencesProvider.overrideWithValue(prefs),
  ];
  // Firebase only for the real API (T-6.1): mock builds never start it.
  final modes = ProviderContainer();
  final real = modes.read(apiModeProvider) == ApiMode.real;
  modes.dispose();
  final firebaseReady = real && await initializeFirebase();
  // Crashlytics needs Firebase, so it's real-API builds only too.
  final CrashReporter reporter = firebaseReady
      ? await startCrashReporting(clientInfo: clientInfo, prefs: prefs)
      : const NoopCrashReporter();
  if (reporter.enabled) {
    ApiResponse.onUnexpectedData = (error, stack) =>
        reporter.recordError(error, stack);
  }
  runApp(
    ProviderScope(
      overrides: [
        ...overrides,
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        crashReporterProvider.overrideWithValue(reporter),
      ],
      child: const JawroamApp(),
    ),
  );
}
