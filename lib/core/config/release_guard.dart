// What a release build shows instead of the app when it was built without
// the real API's `--dart-define` values (`AppConfig.releaseProblem`).

import 'package:flutter/widgets.dart';

/// A plain screen with [message]. It has no theme, localisation or
/// providers on purpose: nothing of the app starts. The text is for whoever
/// made the build, so it's in English.
class ReleaseConfigErrorApp extends StatelessWidget {
  const ReleaseConfigErrorApp({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This build is not configured',
                  style: TextStyle(
                    color: Color(0xFFB3261E),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF1C1B1F),
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
