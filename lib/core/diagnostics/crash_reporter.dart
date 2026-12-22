// Crash and error reporting (Firebase Crashlytics), behind an interface so
// mock mode and tests never touch Firebase.

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The debug-only test crashes (see `lib/dev/crash_test_sheet.dart`).
enum TestCrash {
  /// A native crash (`FirebaseCrashlytics.crash()`): the app closes.
  native,

  /// An uncaught Dart exception: reported as fatal, the app keeps running.
  dart,

  /// A non-fatal error, like a failed API call.
  nonFatal,
}

/// Where crashes and errors go.
///
/// Implementations scrub personal data ([scrubPersonalData] in
/// `scrub.dart`) from every message before it's sent. Callers still never
/// pass phone numbers, names, emails, tokens, ICCIDs or activation codes.
abstract interface class CrashReporter {
  /// `false` for [NoopCrashReporter]: nothing is reported, and code that
  /// only feeds the reporter (context keys, the test-crash sheet) skips its
  /// work.
  bool get enabled;

  /// Reports [error]. [fatal] marks a crash (an uncaught error), otherwise
  /// it's a non-fatal.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    Iterable<String> information = const [],
    bool fatal = false,
  });

  /// A custom key shown with every later report (locale, route…).
  Future<void> setKey(String key, Object value);

  /// The internal user id, or `null` for a guest. Never the phone.
  Future<void> setUserId(String? id);

  /// A breadcrumb line shown with the next report.
  Future<void> log(String message);

  /// Triggers a [TestCrash], so the dashboard can be checked.
  Future<void> testCrash(TestCrash kind);
}

/// Reports nothing: mock mode, tests, and real builds where Firebase didn't
/// start.
class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  bool get enabled => false;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    Iterable<String> information = const [],
    bool fatal = false,
  }) async {}

  @override
  Future<void> setKey(String key, Object value) async {}

  @override
  Future<void> setUserId(String? id) async {}

  @override
  Future<void> log(String message) async {}

  @override
  Future<void> testCrash(TestCrash kind) async {}
}

/// The app's [CrashReporter]. [NoopCrashReporter] unless `main()` started
/// Crashlytics (real-API builds only), so tests never report.
final crashReporterProvider = Provider<CrashReporter>(
  (ref) => const NoopCrashReporter(),
);
