// The simulated network delay of the mock API.

/// How long every mock call waits before answering, to make loading states
/// visible.
///
/// `test/flutter_test_config.dart` sets [duration] to zero for every test.
abstract final class MockDelay {
  /// The delay the app uses (TASKS.md "Mock and real API": about 400 ms).
  static const Duration standard = Duration(milliseconds: 400);

  /// The current delay. Set it to change every mock call, for example
  /// `Duration.zero` in tests or a longer value to check loading states.
  static Duration duration = standard;

  /// Waits [duration].
  static Future<void> wait() {
    final delay = duration;
    return delay <= Duration.zero ? Future.value() : Future.delayed(delay);
  }
}
