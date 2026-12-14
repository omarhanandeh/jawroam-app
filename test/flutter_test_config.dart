// Runs before every test file (Flutter's test configuration hook).

import 'dart:async';

import 'package:jawroam_app/core/mock/mock_delay.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Mock calls answer at once in tests.
  MockDelay.duration = Duration.zero;
  await testMain();
}
