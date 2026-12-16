// The fixtures in assets/mock_api come from tool/gen_mock_fixtures.py:
// running it must reproduce every committed file byte for byte, so no
// fixture is edited by hand and lost at the next regeneration.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the generator reproduces every committed fixture', () async {
    final ProcessResult result;
    try {
      result = await Process.run('python3', [
        'tool/gen_mock_fixtures.py',
        '--check',
      ]);
    } on ProcessException {
      markTestSkipped('python3 is not installed');
      return;
    }
    expect(
      result.exitCode,
      0,
      reason: '${result.stdout}${result.stderr}',
    );
  });
}
