// The Store tab for guests (01; Stitch `e2adfe87`).
//
// Top to bottom: the header with Login, the search box (it opens All
// destinations, 01.1), the compat banner, the promo carousel, the
// Countries / Regions / Global tabs and the list of the selected tab, and
// the floating WhatsApp button.
//
// - Countries shows "الأكثر طلباً": `home.popular`, then "عرض كل الدول
//   (+N)" with N from `home.tabs.countries.count`, then "وجهات مميزة":
//   `home.featured_regions`, hidden when empty. Stitch has no frame for
//   that section; it reuses the popular list's heading and rows (agreed
//   layout, 2026-12-20).
// - Regions and Global show their whole list from `GET /destinations?type=`
//   (a few rows each), so they have neither the heading nor the link.
//
// While `/home` loads, the carousel and the rows are skeletons; when it
// fails, everything under the compat banner becomes an error with retry.
// A retry, or a refresh after an error, shows the skeletons again.
// Pull to refresh loads it again.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bidi.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/promo_carousel.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/underline_tabs.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../core/widgets/refresh_feedback.dart';
import '../../../l10n/app_localizations.dart';
import '../../device_check/presentation/widgets/device_compat_banner.dart';
import '../domain/destination.dart';
import '../domain/home_data.dart';
import 'store_controller.dart';
import 'widgets/destination_tile.dart';
import 'widgets/store_banner_carousel.dart';
import 'widgets/store_header.dart';

class StorePage extends ConsumerWidget {
  const StorePage({super.key});

  /// Room under the last row so the WhatsApp button doesn't cover it.
  static const double _fabClearance = 88;

  /// Gap between the page's blocks (Stitch: `gap-4`).
  static const double _blockGap = AppSpacing.md;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final tab = ref.watch(storeTabProvider);
    final home = ref.watch(storeHomeProvider);

    final List<Widget> content;
    if (home.hasValue) {
      content = _loaded(context, ref, home.requireValue, tab);
    } else if (home.hasError && !home.isLoading) {
      content = [
        ErrorView(
          error: home.error,
          onRetry: () => ref.invalidate(storeHomeProvider),
        ),
      ];
    } else {
      content = [
        const _CarouselSkeleton(),
        const SizedBox(height: _blockGap),
        _tabs(context, ref, tab),
        const SizedBox(height: _blockGap),
        const _RowsSkeleton(),
      ];
    }

    return Scaffold(
      appBar: const StoreHeader(),
      floatingActionButton: const WhatsAppFab(),
      body: RefreshIndicator(
        onRefresh: () => refreshOrToast(context, () => refreshStore(ref, tab)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            _fabClearance,
          ),
          children: [
            SearchField.button(
              height: 56,
              hint: t.storeSearchHint,
              onTap: () => context.push(
                AppRoutes.allDestinations(tab, focusSearch: true),
              ),
            ),
            const SizedBox(height: _blockGap),
            const DeviceCompatBanner(),
            const SizedBox(height: _blockGap),
            ...content,
          ],
        ),
      ),
    );
  }

  List<Widget> _loaded(
    BuildContext context,
    WidgetRef ref,
    HomeData home,
    DestinationType tab,
  ) {
    return [
      if (home.banners.isNotEmpty) ...[
        StoreBannerCarousel(banners: home.banners),
        const SizedBox(height: _blockGap),
      ],
      _tabs(context, ref, tab),
      if (tab == DestinationType.country) ...[
        ..._popular(context, home),
        ..._featuredRegions(context, home),
      ] else ...[
        const SizedBox(height: _blockGap),
        _TabList(type: tab),
      ],
    ];
  }

  Widget _tabs(BuildContext context, WidgetRef ref, DestinationType tab) {
    final t = AppLocalizations.of(context)!;
    const order = DestinationType.values;
    return UnderlineTabs(
      labels: [t.storeTabCountries, t.storeTabRegions, t.storeTabGlobal],
      selected: order.indexOf(tab),
      onChanged: (i) => ref.read(storeTabProvider.notifier).select(order[i]),
    );
  }

  /// The Countries tab: "الأكثر طلباً", the popular rows and the link to
  /// every country.
  List<Widget> _popular(BuildContext context, HomeData home) {
    final t = AppLocalizations.of(context)!;
    final count = home.tabs.countries;
    return [
      const SizedBox(height: 10),
      _SectionHeading(t.storeMostPopular),
      const SizedBox(height: _blockGap),
      if (home.popular.isEmpty) const _EmptyList() else _Rows(home.popular),
      if (count > 0) ...[
        const SizedBox(height: AppSpacing.xs),
        _ShowAllLink(
          label: t.storeShowAllCountries(ltrIsolate('+$count')),
          onTap: () =>
              context.push(AppRoutes.allDestinations(DestinationType.country)),
        ),
      ],
    ];
  }

  /// The Countries tab, under the popular countries: "وجهات مميزة" and the
  /// featured region and global rows. Nothing when the list is empty (or an
  /// older backend doesn't send it).
  List<Widget> _featuredRegions(BuildContext context, HomeData home) {
    if (home.featuredRegions.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpacing.lg),
      _SectionHeading(AppLocalizations.of(context)!.storeFeaturedRegions),
      const SizedBox(height: _blockGap),
      _Rows(home.featuredRegions),
    ];
  }
}

/// A list heading on the Countries tab, such as "الأكثر طلباً".
class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.labelLg.copyWith(
          color: AppColors.of(context).primary,
        ),
      ),
    );
  }
}

/// The Regions or Global tab: its whole list.
class _TabList extends ConsumerWidget {
  const _TabList({required this.type});

  final DestinationType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(storeDestinationsProvider(type));
    if (list.hasValue) {
      final items = list.requireValue.items;
      return items.isEmpty ? const _EmptyList() : _Rows(items);
    }
    if (list.hasError && !list.isLoading) {
      return ErrorView(
        error: list.error,
        title: AppLocalizations.of(context)!.storeDestinationsFailed,
        onRetry: () => ref.invalidate(storeDestinationsProvider(type)),
      );
    }
    return const _RowsSkeleton(count: 3);
  }
}

/// Destination rows 12px apart; each opens its package page (02 or 03).
class _Rows extends StatelessWidget {
  const _Rows(this.destinations);

  final List<Destination> destinations;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, destination) in destinations.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.gutter),
          DestinationTile(
            destination: destination,
            onTap: () => context.push(
              AppRoutes.destination(destination.type, destination.slug),
            ),
          ),
        ],
      ],
    );
  }
}

/// "عرض كل الدول (+190)" with an arrow that points forward.
class _ShowAllLink extends StatelessWidget {
  const _ShowAllLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Semantics(
        link: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.rMd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelLg.copyWith(
                        color: colors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // The symbol mirrors itself: it points left in Arabic.
                  Icon(
                    Symbols.arrow_forward,
                    size: 18,
                    color: colors.secondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Text(
        AppLocalizations.of(context)!.storeListEmpty,
        textAlign: TextAlign.center,
        style: AppTextStyles.bodyMd.copyWith(
          color: AppColors.of(context).textMuted,
        ),
      ),
    );
  }
}

/// The promo carousel while `/home` loads: a slide and the dots' space.
class _CarouselSkeleton extends StatelessWidget {
  const _CarouselSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: PromoCarousel.slideFraction,
          child: Skeleton(
            height: PromoCarousel.height,
            borderRadius: AppRadius.rLg,
          ),
        ),
        SizedBox(height: 16),
      ],
    );
  }
}

/// [count] destination-row skeletons, announced once as "Loading".
class _RowsSkeleton extends StatelessWidget {
  const _RowsSkeleton({this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context)!.loadingLabel,
      liveRegion: true,
      excludeSemantics: true,
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.gutter),
            const SkeletonRow(),
          ],
        ],
      ),
    );
  }
}
