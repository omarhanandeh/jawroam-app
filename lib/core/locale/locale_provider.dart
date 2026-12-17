// The app's language: Arabic (RTL) by default, or English (LTR).

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/account/data/account_repository.dart';
import '../session/session_provider.dart';
import '../storage/prefs.dart';

/// The languages the app supports. The first is the default.
const List<Locale> appLocales = [Locale('ar'), Locale('en')];

/// Holds the current language and saves it in [sharedPreferencesProvider].
///
/// The saved language is read synchronously when the provider is built, so
/// the first frame is already in the right language and direction.
/// When signed in, a switch is also saved with `PATCH /settings`.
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
    await _saveOnServer(next.languageCode);
  }

  /// When signed in, saves [code] with `PATCH /settings` (API.md §5.3) and
  /// keeps the returned user. A failure keeps the new language: the server
  /// value is only a stored preference, and `Accept-Language` decides the
  /// language of every response.
  Future<void> _saveOnServer(String code) async {
    final session = ref.read(sessionProvider);
    if (session is! SessionSignedIn) return;
    try {
      final user = await ref
          .read(accountRepositoryProvider)
          .updateSettings(locale: code);
      final now = ref.read(sessionProvider);
      // Only for the session that asked, and only the latest choice.
      if (now.token == session.token && state.languageCode == code) {
        await ref.read(sessionProvider.notifier).updateUser(user);
      }
    } catch (e) {
      debugPrint('Locale sync failed: $e');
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
