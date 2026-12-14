// Plain (non-secret) settings kept across restarts, such as the language.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's [SharedPreferences].
///
/// `main()` loads it before the first frame (so the saved language applies
/// from the start) and overrides this provider. Tests call
/// `SharedPreferences.setMockInitialValues` and override it the same way.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'Override sharedPreferencesProvider with SharedPreferences.getInstance() '
    'in main()',
  );
});
