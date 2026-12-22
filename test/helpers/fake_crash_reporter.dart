import 'package:jawroam_app/core/diagnostics/crash_reporter.dart';

/// One reported error.
typedef ReportedError = ({
  Object error,
  StackTrace? stack,
  String? reason,
  List<String> information,
  bool fatal,
});

/// Records what the app reports, without Firebase.
class FakeCrashReporter implements CrashReporter {
  final List<ReportedError> errors = [];
  final Map<String, Object> keys = {};
  final List<String?> userIds = [];
  final List<String> logs = [];
  final List<TestCrash> testCrashes = [];

  @override
  bool get enabled => true;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    Iterable<String> information = const [],
    bool fatal = false,
  }) async {
    errors.add((
      error: error,
      stack: stack,
      reason: reason,
      information: information.toList(),
      fatal: fatal,
    ));
  }

  @override
  Future<void> setKey(String key, Object value) async => keys[key] = value;

  @override
  Future<void> setUserId(String? id) async => userIds.add(id);

  @override
  Future<void> log(String message) async => logs.add(message);

  @override
  Future<void> testCrash(TestCrash kind) async => testCrashes.add(kind);
}
