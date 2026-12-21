// Starting Firebase for push (TASKS T-6.1, T-6.3).

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../firebase_options.dart';

/// Whether `Firebase.initializeApp` succeeded in this run. `false` by
/// default, so mock mode and tests never touch Firebase; `main()` overrides
/// it with the result of [initializeFirebase] in real-API builds only.
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// Starts Firebase with the options from `flutterfire configure`. Returns
/// `false` instead of throwing (an unsupported platform, a broken config),
/// so the app still runs, without push.
Future<bool> initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return true;
  } catch (e) {
    debugPrint('Firebase not started, push is off: $e');
    return false;
  }
}
