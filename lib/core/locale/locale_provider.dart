// The app's language: Arabic (RTL) by default, or English (LTR).

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/prefs.dart';

/// The languages the app supports. The first is the default.
const List<Locale> appLocales = [Locale('ar'), Locale('en')];

/// Holds the current language and saves it in [sharedPreferencesProvider].
///
/// The saved language is read synchronously when the provider is built, so
/// the first frame is already in the right language and direction.
/// Syncing with `PATCH /settings` is added in T-5.4.
class LocaleNotifier extends Notifier<Locale> {
  /// The preferences key holding the language code (`ar` or `en`).
  static const String key = 'locale';

  @override
  Locale build() {
    final saved = ref.read(sharedPreferencesProvider).getString(key);
    return _supported(saved) ?? appLocales.first;
  }

  /// Switches the language at once, then saves it.
  Future<void> setLocale(Locale locale) async {
    final next = _supported(locale.languageCode);
    if (next == null) {
      throw ArgumentError.value(locale, 'locale', 'Not supported');
    }
    if (next == state) return;
    state = next;
    try {
      await ref
          .read(sharedPreferencesProvider)
          .setString(key, next.languageCode);
    } catch (e) {
      // The app is already in the new language; it's only not saved.
      debugPrint('Locale save failed: $e');
    }
  }

  static Locale? _supported(String? code) {
    for (final locale in appLocales) {
      if (locale.languageCode == code) return locale;
    }
    return null;
  }
}

/// The current language. `MaterialApp`, the theme and `Accept-Language`
/// all follow it.
final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);
