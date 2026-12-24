// A destination's packages: a country (02, 02a, 02b; Stitch `52a5384c`,
// `3dd0d92d`, `5a83e53d`), or a region or the global plan (03, 03a, 03b;
// Stitch `5e4d1421`, `8704018e`, `d7d1d2b0`).
//
// Top to bottom, 20px apart: the hero strip, the compat banner (its three
// states are 02 / 02a / 02b and 03 / 03a / 03b; the CTA stays enabled when
// the phone isn't supported, PLAN §0 #10), for regions the "الدول المشمولة
// (34)" button that opens the covered-countries sheet, the Data / Unlimited
// tabs with the filter chips (by duration, or by data amount when
// `filter_by` is `volume`; Unlimited always by duration) and the package
// cards, for countries
// "regional plans that cover this country", and the three feature icons.
// The duration chips show on both tabs: eSIM Access regional unlimited
// packages come as one offer per period (API.md §2.3). The sticky bar says "متابعة • 6.50 د.أ" and
// goes to checkout with the selected offer.
//
// A tab with no packages is hidden. While the page loads it shows
// skeletons; when it fails, an error with retry. Pull to refresh loads it
// again.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/best_value_badge.dart';
import '../../../core/widgets/compat_banner.dart';
import '../../../core/widgets/duration_chips.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/hero_strip.dart';
import '../../../core/widgets/package_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/sticky_cta_bar.dart';
import '../../../core/widgets/underline_tabs.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../core/widgets/refresh_feedback.dart';
import '../../../l10n/app_localizations.dart';
import '../../device_check/presentation/widgets/device_compat_banner.dart';
import '../../store/domain/destination.dart';
import '../domain/destination_details.dart';
import '../domain/package.dart';
import 'destination_packages_controller.dart';
import 'widgets/covered_countries_sheet.dart';
import 'widgets/covering_regions.dart';
import 'widgets/destination_hero.dart';

class DestinationPackagesPage extends ConsumerStatefulWidget {
  const DestinationPackagesPage({
    super.key,
    required this.slug,
    this.packageId,
  });

  final String slug;

  /// `?package_id=`: the package to preselect when it's in the list.
  final int? packageId;

  /// Gap between the page's blocks (Stitch: `space-y-5`).
  static const double blockGap = AppSpacing.lg;

  /// Gap between two package cards (Stitch: `space-y-2.5`).
  static const double cardGap = 10;

  /// What the eye sees between a card and the card under it when that one
  /// has the "best value" badge (Stitch 02: `mt-3`).
  static const double badgeCardGap = 12;

  /// Room under the last block for the WhatsApp button.
  static const double fabClearance = 88;

  @override
  ConsumerState<DestinationPackagesPage> createState() =>
      _DestinationPackagesPageState();
}

class _DestinationPackagesPageState
    extends ConsumerState<DestinationPackagesPage> {
  PackagesSelection? _selection;
  DestinationDetails? _selectionFor;

  /// The selection for [details], made when they first arrive. A reload
  /// (pull to refresh, language change) keeps the selected offer while it's
  /// still in the list.
  PackagesSelection _selectionOf(DestinationDetails details) {
    final current = _selection;
    if (current != null && identical(_selectionFor, details)) return current;
    _selectionFor = details;
    final kept = current != null && current.selected(details.offers) != null;
    return _selection = kept
        ? current
        : PackagesSelection.initial(
            details.offers,
            packageId: widget.packageId,
          );
  }

  void _update(PackagesSelection next) => setState(() => _selection = next);

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(destinationDetailsProvider(widget.slug));
    final details = result.value;
    final selection = details == null ? null : _selectionOf(details);
    final offer = details == null ? null : selection!.selected(details.offers);

    final Widget body;
    if (details != null) {
      body = RefreshIndicator(
        // A failed refresh keeps the packages on screen and says so.
        onRefresh: () => refreshOrToast(
          context,
          () => ref.refresh(destinationDetailsProvider(widget.slug).future),
        ),
        child: _loaded(context, details, selection!),
      );
    } else if (result.hasError && !result.isLoading) {
      body = SingleChildScrollView(
        child: ErrorView(
          error: result.error,
          onRetry: () =>
              ref.invalidate(destinationDetailsProvider(widget.slug)),
        ),
      );
    } else {
      body = const _PageSkeleton();
    }

    return Scaffold(
      appBar: AppTopBar(title: details?.destination.name),
      floatingActionButton: const WhatsAppFab(),
      bottomNavigationBar: offer == null
          ? null
          : _ContinueBar(offer: offer, slug: widget.slug),
      body: body,
    );
  }

  Widget _loaded(
    BuildContext context,
    DestinationDetails details,
    PackagesSelection selection,
  ) {
    final t = AppLocalizations.of(context)!;
    final offers = details.offers;
    final tabs = offers.tabs;
    final tab = selection.tab;
    const margin = EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(
        top: AppSpacing.md,
        bottom: DestinationPackagesPage.fabClearance,
      ),
      children: [
        Padding(
          padding: margin,
          child: DestinationHero(details: details),
        ),
        const SizedBox(height: DestinationPackagesPage.blockGap),
        const Padding(padding: margin, child: DeviceCompatBanner()),
        const SizedBox(height: DestinationPackagesPage.blockGap),
        if (details.destination.type != DestinationType.country &&
            details.coveredCountries.isNotEmpty) ...[
          Padding(
            padding: margin,
            child: CoveredCountriesButton(countries: details.coveredCountries),
          ),
          const SizedBox(height: DestinationPackagesPage.blockGap),
        ],
        if (tab == null)
          Padding(
            padding: margin,
            child: EmptyState.compact(
              icon: Symbols.sim_card,
              title: t.packagesEmpty,
            ),
          )
        else ...[
          Padding(
            padding: margin,
            child: UnderlineTabs(
              labels: [
                for (final type in tabs)
                  switch (type) {
                    PackageType.data => t.packagesTabData,
                    PackageType.unlimited => t.packagesTabUnlimited,
                  },
              ],
              selected: tabs.indexOf(tab),
              onChanged: (i) => _update(selection.selectTab(offers, tabs[i])),
            ),
          ),
          // 12px from the tabs to the pills, which sit centred in a 48px
          // tap area.
          const SizedBox(height: 12 - _chipInset),
          DurationChips(
            chips: offers.chips(tab),
            total: offers.ofType(tab).length,
            selected: selection.chip,
            onChanged: (value) => _update(selection.selectChip(offers, value)),
            padding: margin,
          ),
          Padding(
            padding: margin,
            child: _PackageList(
              offers: selection.visible(offers),
              selectedId: selection.offerId,
              onSelect: (p) => _update(selection.selectOffer(p)),
            ),
          ),
        ],
        if (details.coveringRegions.isNotEmpty) ...[
          const SizedBox(height: DestinationPackagesPage.blockGap),
          Padding(
            padding: margin,
            child: CoveringRegions(
              countryName: details.destination.name,
              regions: details.coveringRegions,
            ),
          ),
        ],
        const SizedBox(height: DestinationPackagesPage.blockGap + 4),
        const Padding(padding: margin, child: _FeatureIcons()),
      ],
    );
  }

  /// How far a duration pill sits inside its 48px tap area.
  static const double _chipInset =
      (AppSpacing.minTouchTarget - DurationChips.height) / 2;
}

/// The package cards of the tab and duration, 10px apart, 16px under the
/// chips. A card with the "best value" badge reserves the badge's height
/// above itself, so the gap before it is cut by that much: the eye sees
/// 12px between it and the card above, as in Stitch 02.
class _PackageList extends StatelessWidget {
  const _PackageList({
    required this.offers,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Package> offers;
  final String? selectedId;
  final ValueChanged<Package> onSelect;

  static const double _topGap = 16 - _DestinationPackagesPageState._chipInset;

  static double _gapBefore(Package offer, double visible) => offer.bestValue
      ? (visible - BestValueBadge.overhang).clamp(0, visible)
      : visible;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, offer) in offers.indexed) ...[
          SizedBox(
            height: i == 0
                ? _gapBefore(offer, _topGap)
                : _gapBefore(
                    offer,
                    offer.bestValue
                        ? DestinationPackagesPage.badgeCardGap
                        : DestinationPackagesPage.cardGap,
                  ),
          ),
          PackageCard(
            key: ValueKey(offer.offerId),
            package: offer,
            selected: offer.offerId == selectedId,
            onTap: () => onSelect(offer),
          ),
        ],
      ],
    );
  }
}

/// "متابعة • 6.50 د.أ" with a forward arrow, to checkout.
class _ContinueBar extends StatelessWidget {
  const _ContinueBar({required this.offer, required this.slug});

  final Package offer;
  final String slug;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final price = formatMoney(
      offer.price.amount,
      offer.price.currency,
      locale,
      isolateNumber: true,
    );
    return StickyCtaBar(
      cta: AppButton.primary(
        label: t.packagesContinue(price),
        // The symbol mirrors itself: it points left in Arabic.
        trailingIcon: Symbols.arrow_forward,
        expand: true,
        onPressed: () => context.push(checkoutLocationFor(offer, slug: slug)),
      ),
    );
  }
}

/// Three small icons: install with QR, WhatsApp support, turn it on when
/// you land (Stitch 02: 36px white circles with a border, 18px icons,
/// 11/500 muted labels).
class _FeatureIcons extends StatelessWidget {
  const _FeatureIcons();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final items = [
      (Symbols.qr_code_2, t.packagesFeatureQr),
      (Symbols.support_agent, t.packagesFeatureSupport),
      (Symbols.flight_land, t.packagesFeatureArrival),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (icon, label)) in items.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _FeatureIcon(icon: icon, label: label),
          ),
        ],
      ],
    );
  }
}

class _FeatureIcon extends StatelessWidget {
  const _FeatureIcon({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border),
            ),
            child: ExcludeSemantics(
              child: Icon(icon, size: 18, color: colors.secondary),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 14 / 11,
              fontWeight: FontWeight.w500,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The page while it loads: the hero, banner, tabs, chips and cards.
class _PageSkeleton extends StatelessWidget {
  const _PageSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context)!.loadingLabel,
      liveRegion: true,
      excludeSemantics: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.md,
          AppSpacing.screenMargin,
          0,
        ),
        children: [
          const Skeleton(height: HeroStrip.height, borderRadius: AppRadius.rXl),
          const SizedBox(height: DestinationPackagesPage.blockGap),
          const Skeleton(height: CompatBanner.height),
          const SizedBox(height: DestinationPackagesPage.blockGap),
          const Skeleton(height: UnderlineTabs.height),
          const SizedBox(height: 12),
          const Row(
            children: [
              Skeleton(
                width: 72,
                height: DurationChips.height,
                borderRadius: AppRadius.rFull,
              ),
              SizedBox(width: AppSpacing.sm),
              Skeleton(
                width: 88,
                height: DurationChips.height,
                borderRadius: AppRadius.rFull,
              ),
              SizedBox(width: AppSpacing.sm),
              Skeleton(
                width: 88,
                height: DurationChips.height,
                borderRadius: AppRadius.rFull,
              ),
            ],
          ),
          for (var i = 0; i < 4; i++) ...[
            SizedBox(height: i == 0 ? 16 : DestinationPackagesPage.cardGap),
            const Skeleton(height: 72, borderRadius: AppRadius.rLg),
          ],
        ],
      ),
    );
  }
}
