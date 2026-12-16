// The EN / ع language pill of the auth screens' top bar (Stitch 10, 10.1,
// 10.2, 10.3): a 36px `surfaceContainer` pill with the `language` icon and
// the other language's short name.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../locale/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// Switches between Arabic and English. Shows "EN" in Arabic and "ع" in
/// English: the language it switches to.
class LanguagePill extends ConsumerWidget {
  const LanguagePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final isArabic = ref.watch(localeProvider).languageCode == 'ar';
    return Semantics(
      button: true,
      label: t.languageSwitchLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: AppSpacing.minTouchTarget,
        child: Center(
          child: Material(
            color: colors.surfaceContainer,
            borderRadius: AppRadius.rFull,
            child: InkWell(
              borderRadius: AppRadius.rFull,
              onTap: () => ref
                  .read(localeProvider.notifier)
                  .setLocale(Locale(isArabic ? 'en' : 'ar')),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.language, size: 16, color: colors.textPrimary),
                    const SizedBox(width: 4),
                    Text(
                      isArabic ? 'EN' : 'ع',
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.textPrimary,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
