// The app is portrait only: its screens are designed for a phone held
// upright. The Android manifest and the iOS Info.plist say the same, so the
// first frame is already upright.

import 'package:flutter/services.dart';

/// Keeps the app upright.
Future<void> lockPortrait() =>
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
