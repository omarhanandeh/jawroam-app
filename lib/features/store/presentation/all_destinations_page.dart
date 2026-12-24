// All destinations (01.1; Stitch `d9680c72`): the whole catalogue of one
// tab, searchable.
//
// The search box, the Countries / Regions / Global tabs and the count line
// stay put while the rows scroll under them. The search is sent to the
// server (`GET /destinations?type=&search=`) and is kept when the tab
// changes. When a search finds nothing on a tab, the no-results card links
// to the other two tabs.
//
// `?tab=` picks the first tab, and `?focus=search` focuses the search box
// (the Store's search opens the page that way).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/underline_tabs.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/destination.dart';
import 'all_destinations_controller.dart';
import 'widgets/destination_tile.dart';

class AllDestinationsPage extends ConsumerStatefulWidget {
  const AllDestinationsPage({
    super.key,
    this.args = const AllDestinationsArgs(),
  });

  final AllDestinationsArgs args;

  @override
  ConsumerState<AllDestinationsPage> createState() =>
      _AllDestinationsPageState();
}

class _AllDestinationsPageState extends ConsumerState<AllDestinationsPage> {
  late DestinationType _tab = widget.args.tab;
  String _search = '';

  /// The last results shown on each tab, kept on screen while a new search
  /// on that tab loads, so the list doesn't flash to skeletons per keystroke.
  final Map<DestinationType, DestinationList> _shown = {};

  static const List<DestinationType> _order = DestinationType.values;

  /// Room under the last row for the WhatsApp button.
  static const double _fabClearance = 88;

  final FocusNode _searchFocus = FocusNode();

  DestinationQuery get _query => (type: _tab, search: _search);

  /// The same page opened again with other queries (for example a `go` to
  /// another `?tab=`) keeps its search but follows the new tab and focus.
  @override
  void didUpdateWidget(AllDestinationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final args = widget.args;
    if (args == oldWidget.args) return;
    _tab = args.tab;
    if (args.focusSearch) _searchFocus.requestFocus();
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  void _selectTab(DestinationType tab) {
    if (tab != _tab) setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final result = ref.watch(allDestinationsProvider(_query));
    if (result.hasValue && !result.isLoading) {
      _shown[_tab] = result.requireValue;
    }
    final list = result.hasValue && !result.isLoading
        ? result.requireValue
        : _shown[_tab];

    return Scaffold(
      appBar: AppTopBar(title: t.allDestinationsTitle),
      floatingActionButton: const WhatsAppFab(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              12,
              AppSpacing.screenMargin,
              AppSpacing.sm,
            ),
            child: SearchField(
              // 48, not the frame's 44: the minimum touch target (T-R.4).
              hint: t.allDestinationsSearchHint,
              focusNode: _searchFocus,
              autofocus: widget.args.focusSearch,
              maxLength: destinationSearchMaxLength,
              onChanged: (query) =>
                  setState(() => _search = capDestinationSearch(query)),
            ),
          ),
          UnderlineTabs(
            labels: [t.storeTabCountries, t.storeTabRegions, t.storeTabGlobal],
            selected: _order.indexOf(_tab),
            onChanged: (i) => _selectTab(_order[i]),
          ),
          _CountLine(type: _tab, count: list?.total),
          Expanded(child: _body(context, result, list)),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AsyncValue<DestinationList> result,
    DestinationList? list,
  ) {
    if (list == null) {
      if (result.hasError && !result.isLoading) {
        return SingleChildScrollView(
          child: ErrorView(
            error: result.error,
            onRetry: () => ref.invalidate(allDestinationsProvider(_query)),
          ),
        );
      }
      return const SkeletonList(
        count: 8,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin),
      );
    }

    // A failed search with older results on screen: say so above them.
    final failed = result.hasError && !result.isLoading;
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.screenMargin,
      0,
      AppSpacing.screenMargin,
      _fabClearance,
    );
    if (failed || list.items.isEmpty) {
      return ListView(
        padding: padding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (failed)
            ErrorView(
              error: result.error,
              onRetry: () => ref.invalidate(allDestinationsProvider(_query)),
            )
          else
            _empty(context),
        ],
      );
    }
    return ListView.separated(
      padding: padding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: list.items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, i) {
        final destination = list.items[i];
        return DestinationTile(
          destination: destination,
          showPopularBadge: true,
          showAltName: true,
          onTap: () => context.push(
            AppRoutes.destination(destination.type, destination.slug),
          ),
        );
      },
    );
  }

  /// No results for the search, with links to the other tabs; or, without
  /// a search, a tab that has no destinations at all.
  Widget _empty(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    if (_search.isEmpty) {
      return EmptyState.compact(
        icon: Symbols.travel_explore,
        title: t.storeListEmpty,
      );
    }
    final labels = {
      DestinationType.country: t.storeTabCountries,
      DestinationType.region: t.storeTabRegions,
      DestinationType.global: t.storeTabGlobal,
    };
    return EmptyState.compact(
      icon: Symbols.travel_explore,
      title: t.allDestinationsNoResults,
      subtitle: t.allDestinationsNoResultsHint,
      links: [
        for (final type in _order)
          if (type != _tab)
            _TabLink(label: labels[type]!, onTap: () => _selectTab(type)),
      ],
    );
  }
}

/// "6 دول": how many destinations the current tab and search have. Empty
/// (but the same height) until the first results arrive.
class _CountLine extends StatelessWidget {
  const _CountLine({required this.type, required this.count});

  final DestinationType type;
  final int? count;

  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final count = this.count;
    final text = count == null
        ? ''
        : switch (type) {
            DestinationType.country => t.destinationCountriesCount(count),
            DestinationType.region => t.allDestinationsRegionsCount(count),
            DestinationType.global => t.allDestinationsGlobalCount(count),
          };
    return SizedBox(
      height: height,
      child: Padding(
        padding: AppSpacing.screenPadding,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            liveRegion: true,
            child: Text(
              text,
              style: AppTextStyles.labelMd.copyWith(
                color: AppColors.of(context).textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A link to another tab in the no-results card.
class _TabLink extends StatelessWidget {
  const _TabLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTextStyles.labelLg.copyWith(
                  color: AppColors.of(context).secondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
