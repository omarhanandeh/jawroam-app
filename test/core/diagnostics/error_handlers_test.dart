import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/diagnostics/crash_reporter.dart';
import 'package:jawroam_app/core/diagnostics/error_handlers.dart';

import '../../helpers/fake_crash_reporter.dart';

void main() {
  test('crash reporting is off unless main() turns it on', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(crashReporterProvider).enabled, isFalse);
  });

  test('Flutter and async errors are reported as fatal', () {
    final reporter = FakeCrashReporter();
    final flutterBefore = FlutterError.onError;
    final presentBefore = FlutterError.presentError;
    final dispatcherBefore = PlatformDispatcher.instance.onError;
    final presented = <FlutterErrorDetails>[];
    try {
      FlutterError.presentError = presented.add;
      installErrorHandlers(reporter);

      FlutterError.onError!(
        FlutterErrorDetails(
          exception: StateError('layout broke'),
          stack: StackTrace.current,
          context: ErrorDescription('while laying out'),
        ),
      );
      final handled = PlatformDispatcher.instance.onError!(
        ArgumentError('async broke'),
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(presented, hasLength(1), reason: 'still printed');
      expect(reporter.errors.map((e) => e.fatal), [true, true]);
      expect(reporter.errors[0].error.toString(), contains('layout broke'));
      expect(reporter.errors[0].reason, 'while laying out');
      expect(reporter.errors[1].error, isA<ArgumentError>());
    } finally {
      FlutterError.onError = flutterBefore;
      FlutterError.presentError = presentBefore;
      PlatformDispatcher.instance.onError = dispatcherBefore;
    }
  });

  test('silent Flutter errors are printed but not reported', () {
    final reporter = FakeCrashReporter();
    final flutterBefore = FlutterError.onError;
    final presentBefore = FlutterError.presentError;
    final dispatcherBefore = PlatformDispatcher.instance.onError;
    try {
      FlutterError.presentError = (_) {};
      installErrorHandlers(reporter);
      FlutterError.onError!(
        FlutterErrorDetails(exception: Exception('image 404'), silent: true),
      );
      expect(reporter.errors, isEmpty);
    } finally {
      FlutterError.onError = flutterBefore;
      FlutterError.presentError = presentBefore;
      PlatformDispatcher.instance.onError = dispatcherBefore;
    }
  });
}
