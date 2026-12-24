// Records what `url_launcher` is asked to open, without opening anything.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers `url_launcher`'s platform channel and records each URL opened.
List<String> mockUrlLauncher(WidgetTester tester) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final launched = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
    call,
  ) async {
    final args = call.arguments as Map?;
    if (call.method == 'launch') launched.add(args!['url'] as String);
    return true;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
  return launched;
}
