// Crashlytics, for real-API builds once Firebase has started.

import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/interceptors/client_headers_interceptor.dart';
import 'crash_reporter.dart';
import 'error_handlers.dart';
import 'scrub.dart';

/// Set before a debug-build test crash, so the next launch sends it.
const String kTestCrashPendingKey = 'crashlytics.test_crash_pending';

/// Starts crash reporting. Call only when Firebase has started, which
/// `main()` does only for the real API.
///
/// - **Release and profile builds** send reports.
/// - **Debug builds** keep collection off, so testing doesn't fill the
///   dashboard. Reports a debug run writes are deleted at the next launch,
///   except after a test crash ([CrashReporter.testCrash]): then the next
///   launch sends them.
///
/// Installs the global error handlers ([installErrorHandlers]) and sets the
/// keys that don't change while the app runs. Returns [NoopCrashReporter]
/// if Crashlytics can't start, so the app runs without it.
Future<CrashReporter> startCrashReporting({
  required ClientInfo clientInfo,
  required SharedPreferences prefs,
}) async {
  final crashlytics = FirebaseCrashlytics.instance;
  try {
    await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
    if (kDebugMode) {
      if (prefs.getBool(kTestCrashPendingKey) ?? false) {
        await prefs.remove(kTestCrashPendingKey);
        await crashlytics.sendUnsentReports();
        debugPrint('Crashlytics: sent the test crash from the last run');
      } else {
        await crashlytics.deleteUnsentReports();
      }
    }
  } catch (e) {
    debugPrint('Crashlytics not started: $e');
    return const NoopCrashReporter();
  }
  final reporter = FirebaseCrashReporter(crashlytics, prefs);
  installErrorHandlers(reporter);
  unawaited(reporter.setKey('app_version', clientInfo.appVersion));
  unawaited(reporter.setKey('platform', clientInfo.platform));
  return reporter;
}

/// [CrashReporter] on Crashlytics. Every message is passed through
/// [scrubPersonalData] first.
class FirebaseCrashReporter implements CrashReporter {
  FirebaseCrashReporter(this._crashlytics, this._prefs);

  final FirebaseCrashlytics _crashlytics;
  final SharedPreferences _prefs;

  @override
  bool get enabled => true;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    Iterable<String> information = const [],
    bool fatal = false,
  }) {
    return _crashlytics.recordError(
      scrubPersonalData(error.toString()),
      stack,
      reason: reason == null ? null : scrubPersonalData(reason),
      information: information.map(scrubPersonalData),
      // Uncaught errors are printed by the handlers; API failures are in
      // the debug API log already.
      printDetails: false,
      fatal: fatal,
    );
  }

  @override
  Future<void> setKey(String key, Object value) => _crashlytics.setCustomKey(
    key,
    value is String ? scrubPersonalData(value) : value,
  );

  @override
  Future<void> setUserId(String? id) =>
      _crashlytics.setUserIdentifier(id ?? '');

  @override
  Future<void> log(String message) =>
      _crashlytics.log(scrubPersonalData(message));

  @override
  Future<void> testCrash(TestCrash kind) async {
    // Debug builds don't send: the next launch sends this one.
    if (kDebugMode) await _prefs.setBool(kTestCrashPendingKey, true);
    await log('Test crash: ${kind.name}');
    switch (kind) {
      case TestCrash.native:
        _crashlytics.crash();
      case TestCrash.dart:
        // Uncaught on purpose: goes through PlatformDispatcher.onError.
        unawaited(
          Future<void>(() => throw StateError('Crashlytics test (Dart)')),
        );
      case TestCrash.nonFatal:
        await recordError(
          StateError('Crashlytics test (non-fatal)'),
          StackTrace.current,
          reason: 'test from the debug menu',
        );
    }
  }
}
