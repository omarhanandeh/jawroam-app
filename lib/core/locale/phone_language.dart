// The phone's own language (its system locale), as opposed to the app's
// language in `localeProvider`. Install guides send it as `phone_language`
// (API.md §3.5) so their screenshots and video match what the user sees in
// their phone's Settings.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `ar` when the first of [locales] is Arabic, otherwise `en` (the only two
/// values `phone_language` takes). No locales is `en`.
String phoneLanguageOf(List<Locale> locales) =>
    locales.isNotEmpty && locales.first.languageCode == 'ar' ? 'ar' : 'en';

/// The phone's system language, `ar` or `en`, read from the platform each
/// time it's built. Tests override it, or set
/// `tester.platformDispatcher.localesTestValue`.
final phoneLanguageProvider = Provider<String>(
  (ref) => phoneLanguageOf(WidgetsBinding.instance.platformDispatcher.locales),
);
