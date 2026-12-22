// Debug-only sheet that triggers a Crashlytics test crash, to check the
// Firebase dashboard. Opened by a long press on the version line in حسابي,
// only in debug builds of the real API (Crashlytics never starts in mock
// mode).
//
// Developer text, not user-facing, so it isn't translated.

import 'package:flutter/material.dart';

import '../core/diagnostics/crash_reporter.dart';
import '../core/widgets/app_bottom_sheet.dart';

/// Shows the sheet.
Future<void> showCrashTestSheet(BuildContext context, CrashReporter reporter) {
  return showAppSheet<void>(
    context: context,
    title: 'Crashlytics test',
    child: _CrashTestOptions(reporter: reporter),
  );
}

class _CrashTestOptions extends StatelessWidget {
  const _CrashTestOptions({required this.reporter});

  final CrashReporter reporter;

  @override
  Widget build(BuildContext context) {
    Future<void> run(TestCrash kind) async {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      await reporter.testCrash(kind);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Recorded. Close the app fully and open it again to send it.',
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Debug builds send nothing until the next launch. '
              'Pick a test, then reopen the app.',
            ),
          ),
          ListTile(
            title: const Text('Native crash'),
            subtitle: const Text('FirebaseCrashlytics.crash(): the app closes'),
            onTap: () => run(TestCrash.native),
          ),
          ListTile(
            title: const Text('Dart exception (fatal)'),
            subtitle: const Text('Uncaught StateError, app keeps running'),
            onTap: () => run(TestCrash.dart),
          ),
          ListTile(
            title: const Text('Non-fatal error'),
            subtitle: const Text('Like a failed API call'),
            onTap: () => run(TestCrash.nonFatal),
          ),
        ],
      ),
    );
  }
}
