// Language sheet (11.3), from Stitch `cab49653`: the "اللغة" sheet with
// العربية and English as option cards; the selected one has the accent
// border and a `check_circle`.
//
// Tapping a language switches the app (and its direction) at once and
// closes the sheet. `LocaleNotifier.setLocale` then saves it on the device,
// reloads `/app-config` in the new language (its legal and device-check
// links are localised), and, when signed in, saves it with
// `PATCH /settings` (API.md §5.3). A failed save keeps the new language.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/locale/locale_provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/selectable_option_card.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the language sheet.
Future<void> showLanguageSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  title: AppLocalizations.of(context)!.profileMenuLanguage,
  child: const LanguageSheet(),
);

class LanguageSheet extends ConsumerWidget {
  const LanguageSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final current = ref.watch(localeProvider).languageCode;

    Widget option(String code, String label, TextDirection direction) =>
        SelectableOptionCard(
          title: label,
          titleDirection: direction,
          indicator: OptionIndicator.check,
          selected: current == code,
          onTap: () {
            Navigator.of(context).pop();
            ref.read(localeProvider.notifier).setLocale(Locale(code));
          },
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        option('ar', t.languageNameArabic, TextDirection.rtl),
        const SizedBox(height: AppSpacing.sm),
        option('en', t.languageNameEnglish, TextDirection.ltr),
      ],
    );
  }
}
