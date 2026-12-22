// The global error handlers that send uncaught errors to the reporter.

import 'package:flutter/foundation.dart';

import 'crash_reporter.dart';

/// Sends uncaught errors to [reporter] as fatal:
///
/// - Flutter framework errors (`FlutterError.onError`), still printed to the
///   console as before. Silent ones (an image that failed to load, for
///   example) are only printed: the framework marks them as not worth
///   reporting.
/// - Uncaught async errors (`PlatformDispatcher.instance.onError`).
void installErrorHandlers(CrashReporter reporter) {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (details.silent) return;
    reportFlutterError(reporter, details, fatal: true);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) debugPrint('Uncaught error: $error\n$stack');
    reporter.recordError(error, stack, fatal: true);
    return true;
  };
}

/// Reports a [FlutterErrorDetails] with its context and the framework's
/// extra information (the widget or render object involved).
Future<void> reportFlutterError(
  CrashReporter reporter,
  FlutterErrorDetails details, {
  required bool fatal,
}) {
  return reporter.recordError(
    details.exceptionAsString(),
    details.stack,
    reason: details.context
        ?.toStringDeep(minLevel: DiagnosticLevel.info)
        .trim(),
    information: [
      for (final node in details.informationCollector?.call() ?? const [])
        node.toString(),
    ],
    fatal: fatal,
  );
}
