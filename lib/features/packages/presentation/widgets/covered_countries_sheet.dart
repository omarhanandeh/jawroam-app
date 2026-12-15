// The countries a region or global plan covers (03, Stitch `5e4d1421`):
// the "الدول المشمولة (34)" button on the page, and the sheet it opens
// with a search field, one row per country and a note at the bottom.
//
// The rows come from `covered_countries` (API.md §3.4): a flag and the
// name, which the API already localised. The frame also shows each
// country's English name, operators and a "5G" tag; the API sends none of
// these per country, so the rows leave them out.
//
// The search runs on the device: the list is already loaded. It ignores
// case, Arabic diacritics and the spelling variants of alef, yaa and taa
// marbuta, and also matches the ISO code ("DE").

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/flag_avatar.dart';
import '../../../../core/widgets/search_field.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/destination_details.dart';

/// [text] folded for searching: lower case, no Arabic diacritics or
/// tatweel, and one form each for alef (أ إ آ ٱ → ا), yaa (ى → ي) and taa
/// marbuta (ة → ه).
String foldSearchText(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().trim().runes) {
    // Harakat, superscript alef and tatweel.
    if ((rune >= 0x064B && rune <= 0x065F) || rune == 0x0670) continue;
    if (rune == 0x0640) continue;
    out.writeCharCode(switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
      0x0649 => 0x064A,
      0x0629 => 0x0647,
      _ => rune,
    });
  }
  return out.toString();
}

/// The countries of [countries] whose name contains [query] or whose code
/// is [query], in their order. An empty query keeps them all.
List<CoveredCountry> filterCoveredCountries(
  List<CoveredCountry> countries,
  String query,
) {
  final q = foldSearchText(query);
  if (q.isEmpty) return countries;
  return [
    for (final c in countries)
      if (foldSearchText(c.name).contains(q) || c.code.toLowerCase() == q) c,
  ];
}

/// Opens the covered-countries sheet for [countries].
Future<void> showCoveredCountriesSheet(
  BuildContext context,
  List<CoveredCountry> countries,
) {
  return showAppSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!
        .coveredCountriesTitle(countries.length),
    scrollable: false,
    child: CoveredCountriesSheet(countries: countries),
  );
}

/// "الدول المشمولة (34)" on 03: up to five overlapping flags with "+29",
/// the label and a chevron, in a 56px white card. Opens the sheet.
class CoveredCountriesButton extends StatelessWidget {
  const CoveredCountriesButton({super.key, required this.countries});

  final List<CoveredCountry> countries;

  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.rLg,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showCoveredCountriesSheet(context, countries),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: FlagStack(
                    flags: [
                      for (final c in countries) (url: c.flagUrl, code: c.code),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    button: true,
                    child: Text(
                      t.coveredCountriesTitle(countries.length),
                      style: AppTextStyles.labelLg.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                // Points to where it leads: left in Arabic, right in English.
                Icon(
                  rtl ? Symbols.chevron_left : Symbols.chevron_right,
                  size: 20,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sheet's body: the search field, the list and the note. The search
/// field and the note stay put while the list scrolls, and the sheet keeps
/// its height while the search narrows the list.
class CoveredCountriesSheet extends StatefulWidget {
  const CoveredCountriesSheet({super.key, required this.countries});

  final List<CoveredCountry> countries;

  /// The height of a row: 12px above and below a 28px flag.
  static const double rowHeight = 52;

  @override
  State<CoveredCountriesSheet> createState() => _CoveredCountriesSheetState();
}

class _CoveredCountriesSheetState extends State<CoveredCountriesSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final shown = filterCoveredCountries(widget.countries, _query);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // The whole list's height (the sheet caps it), so a narrower search
    // doesn't make the sheet jump.
    final listHeight = math.max(
      widget.countries.length * (CoveredCountriesSheet.rowHeight + 1) * scale,
      160.0,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          hint: t.coveredCountriesSearchHint,
          debounce: const Duration(milliseconds: 150),
          onChanged: (q) => setState(() => _query = q),
        ),
        const SizedBox(height: AppSpacing.xs),
        Flexible(
          child: SizedBox(
            height: listHeight,
            child: shown.isEmpty
                ? Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: EmptyState.compact(
                        icon: Symbols.search_off,
                        title: t.coveredCountriesNoResults,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.border.withValues(alpha: 0.6),
                    ),
                    itemBuilder: (context, i) => _CountryRow(country: shown[i]),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        const _RoamingNote(),
      ],
    );
  }
}

class _CountryRow extends StatelessWidget {
  const _CountryRow({required this.country});

  final CoveredCountry country;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: CoveredCountriesSheet.rowHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ExcludeSemantics(
              child: FlagAvatar(
                url: country.flagUrl,
                code: country.code,
                size: FlagSize.sm,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                country.name,
                style: AppTextStyles.labelLg.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "الشريحة بتتحوّل على شبكة الدولة تلقائياً…" with an info icon, on
/// `surfaceLow`.
class _RoamingNote extends StatelessWidget {
  const _RoamingNote();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadius.rMd,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Symbols.info, size: 18, color: colors.secondary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.coveredCountriesNote,
              style: AppTextStyles.labelMd.copyWith(
                fontWeight: FontWeight.w400,
                color: colors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
