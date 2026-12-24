// The device check (09, Stitch `1980073d`) at `/device-check`: this phone's
// card from `GET /devices/check` (API.md §3.7), then the search, the brand
// chips and the catalogue of `GET /devices` (§3.6), the `*#06#` card and the
// WhatsApp button. Tapping a device opens its result sheet (09.1–09.3).
//
// - The catalogue is loaded once and kept on the phone: the copy shows at
//   once and is revalidated with `If-None-Match` ([deviceCatalogProvider]).
//   Search and the chips filter that copy on the phone, so they work
//   offline. Search folds Arabic spellings (`foldSearchText`) and matches
//   the Latin name, the brand and `search_terms`.
// - With "الكل" and no search, each brand shows its popular devices (its
//   first five when none is popular) and "عرض الكل", which selects the
//   brand's chip. A chosen brand, or a search, shows every match.
// - Device names are Latin in both languages; brand names are localised.
// - When this phone matches nothing, its card shows the raw model with no
//   badge, and a neutral card ("ما قدرنا نتأكد من جهازك") offers
//   "دوّر على جهازك" (focuses the search) and the `*#06#` tip.
// - This phone's card follows the check, not the device's own `esim` (an
//   S20 sold in the US answers `varies`). `varies` has no badge: "ليش؟"
//   opens the 09.3 sheet with the explanation and the `*#06#` tip.
// - Debug builds only: a long press on this phone's card checks it again
//   now, past the once-a-day copy.
// - The Stitch frame's minimum-OS badge per brand is left out: the API has
//   no such data. The top bar keeps the app's title (the frame says
//   "فحص جهاز آخر", but the page also opens for this phone).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/utils/search_text.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../core/widgets/refresh_feedback.dart';
import '../../../l10n/app_localizations.dart';
import '../data/device_check_providers.dart';
import '../domain/device.dart';
import 'widgets/device_check_widgets.dart';
import 'widgets/device_result_sheet.dart';

class DeviceCheckPage extends ConsumerStatefulWidget {
  const DeviceCheckPage({super.key, this.launcher});

  /// Opens WhatsApp; `url_launcher` when `null`. For tests.
  final UriLauncher? launcher;

  /// How many devices a brand shows under "الكل" when none is popular.
  static const int collapsedCount = 5;

  @override
  ConsumerState<DeviceCheckPage> createState() => _DeviceCheckPageState();
}

class _DeviceCheckPageState extends ConsumerState<DeviceCheckPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _searchKey = GlobalKey();
  String _query = '';

  /// The selected brand chip; `null` is "الكل".
  String? _brand;

  @override
  void initState() {
    super.initState();
    // Cheap when the copy on the phone is current (once a day).
    Future.microtask(() {
      if (mounted) {
        unawaited(ref.read(deviceCheckProvider.notifier).checkIfStale());
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _focusSearch() {
    final target = _searchKey.currentContext;
    if (target != null) {
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ),
      );
    }
    _searchFocus.requestFocus();
  }

  void _reset() {
    _search.clear();
    setState(() {
      _query = '';
      _brand = null;
    });
  }

  /// This phone's sheet: the check's answer and, when it differs from the
  /// device's own (a different version), the check's note.
  Future<void> _openThisPhone(CatalogDevice device, DeviceCheckResult result) {
    final esim = DeviceEsim.tryParse(result.status.wire) ?? device.esim;
    return _open(
      device,
      esim: esim,
      note: esim == device.esim ? null : result.note,
      thisPhone: true,
    );
  }

  /// Debug builds: checks this phone again now, past the once-a-day copy.
  Future<void> _recheckNow() async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(deviceCheckProvider.notifier).checkIfStale(force: true);
    final status = ref.read(deviceCheckProvider).result?.status;
    messenger.showSnackBar(
      SnackBar(content: Text('Re-checked: ${status?.wire ?? 'no answer'}')),
    );
  }

  Future<void> _open(
    CatalogDevice device, {
    DeviceEsim? esim,
    String? note,
    bool thisPhone = false,
  }) async {
    final action = await showDeviceResultSheet(
      context,
      device: device,
      esim: esim,
      note: note,
      thisPhone: thisPhone,
      launcher: widget.launcher,
    );
    if (!mounted) return;
    switch (action) {
      case DeviceSheetAction.browsePackages:
        context.go(AppRoutes.store);
      case DeviceSheetAction.checkAnother:
        _search.clear();
        setState(() => _query = '');
        _focusSearch();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final catalog = ref.watch(deviceCatalogProvider);
    final check = ref.watch(deviceCheckProvider);
    final client = ref.watch(clientInfoProvider);
    final result = check.result;
    final data = catalog.value;

    // This phone, by the catalogue's copy of the matched device when it has
    // one (its note follows the app's language).
    final matched = data?.byId(result?.device?.id) ?? result?.device;
    final status = result?.status;
    final cardName = matched?.name ?? result?.model ?? client.deviceModel ?? '';
    final unknown = status == DeviceCheckStatus.unknown;
    final openThisPhone = matched == null || result == null || unknown
        ? null
        : () => _openThisPhone(matched, result);
    Widget card = CurrentDeviceCard(
      name: cardName.isEmpty ? t.deviceCheckThisPhone : cardName,
      status: unknown ? null : status,
      checking: check.checking,
      onTap: openThisPhone,
      onWhy: status == DeviceCheckStatus.varies ? openThisPhone : null,
    );
    if (kDebugMode) {
      card = GestureDetector(
        key: const ValueKey('debug-recheck'),
        // A hidden developer shortcut, not a control for screen readers.
        excludeFromSemantics: true,
        onLongPress: _recheckNow,
        child: card,
      );
    }

    const margin = EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin);
    final children = <Widget>[
      Padding(
        padding: margin,
        child: Text(
          t.deviceCheckSubtitle,
          style: AppTextStyles.bodyMd.copyWith(
            color: colors.textMuted,
            height: 22 / 14,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Padding(padding: margin, child: card),
      if (unknown) ...[
        const SizedBox(height: 12),
        Padding(
          padding: margin,
          child: UnknownDeviceCard(onFind: _focusSearch),
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      Padding(
        key: _searchKey,
        padding: margin,
        child: SearchField(
          key: const ValueKey('device-search'),
          controller: _search,
          focusNode: _searchFocus,
          height: 52,
          hint: t.deviceCheckSearchHint,
          onChanged: (query) => setState(() => _query = query),
        ),
      ),
    ];

    if (data != null) {
      children.addAll(_catalog(context, data, matched?.id));
    } else if (catalog.hasError && !catalog.isLoading) {
      children.add(
        ErrorView(
          error: catalog.error,
          onRetry: () => ref.invalidate(deviceCatalogProvider),
        ),
      );
    } else {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.lg,
            AppSpacing.screenMargin,
            0,
          ),
          child: Semantics(
            label: t.loadingLabel,
            liveRegion: true,
            excludeSemantics: true,
            child: Column(
              key: const ValueKey('devices-loading'),
              children: [
                for (var i = 0; i < 5; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.sm),
                  const SkeletonRow(),
                ],
              ],
            ),
          ),
        ),
      );
    }

    children.addAll([
      const SizedBox(height: AppSpacing.xl),
      const Padding(padding: margin, child: EsimTipCard()),
      // Room for the WhatsApp button over the end of the list.
      const SizedBox(height: 88),
    ]);

    return Scaffold(
      appBar: AppTopBar(title: t.deviceCheckTitle),
      floatingActionButton: WhatsAppFab(
        message: t.deviceCheckSupportMessage,
        launcher: widget.launcher,
      ),
      body: RefreshIndicator(
        onRefresh: () => refreshOrToast(
          context,
          ref.read(deviceCatalogProvider.notifier).refresh,
        ),
        child: ListView(
          key: const ValueKey('device-check-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: AppSpacing.md),
          children: children,
        ),
      ),
    );
  }

  /// The chips and the brand groups (or the empty search state).
  List<Widget> _catalog(
    BuildContext context,
    DeviceCatalog data,
    String? currentId,
  ) {
    final t = AppLocalizations.of(context)!;
    final query = foldSearchText(_query);
    final brand = data.brands.any((b) => b.id == _brand) ? _brand : null;
    final filtering = query.isNotEmpty || brand != null;

    // Groups in the brands' order; a device whose brand has no chip comes
    // after them, under its own brand name.
    final groups = <String, List<CatalogDevice>>{
      for (final b in data.brands) b.id: [],
    };
    final names = {for (final b in data.brands) b.id: b.name};
    for (final device in data.items) {
      if (brand != null && device.brandId != brand) continue;
      if (!device.matches(query)) continue;
      (groups[device.brandId] ??= []).add(device);
      names.putIfAbsent(device.brandId, () => device.brandName);
    }
    groups.removeWhere((_, devices) => devices.isEmpty);

    final chips = SizedBox(
      height: AppSpacing.minTouchTarget,
      child: ListView(
        key: const ValueKey('brand-chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenMargin,
        ),
        children: [
          PillChip(
            key: const ValueKey('brand-all'),
            label: t.deviceCheckAllBrands,
            selected: brand == null,
            onTap: () => setState(() => _brand = null),
          ),
          for (final b in data.brands) ...[
            const SizedBox(width: AppSpacing.sm),
            PillChip(
              key: ValueKey('brand-${b.id}'),
              label: b.name,
              selected: b.id == brand,
              onTap: () => setState(() => _brand = b.id),
            ),
          ],
        ],
      ),
    );

    const margin = EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin);
    final out = <Widget>[const SizedBox(height: 12), chips];
    if (groups.isEmpty) {
      out.addAll([
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: margin,
          child: EmptyState.compact(
            icon: Symbols.search_off,
            title: t.deviceCheckNoResultsTitle,
            subtitle: t.deviceCheckNoResultsSubtitle,
            action: AppButton.secondaryCompact(
              key: const ValueKey('show-all-devices'),
              label: t.deviceCheckShowAllDevices,
              onPressed: _reset,
            ),
          ),
        ),
      ]);
      return out;
    }

    for (final MapEntry(key: id, value: devices) in groups.entries) {
      final popular = devices.where((d) => d.popular).toList();
      final List<CatalogDevice> shown;
      final String caption;
      if (filtering) {
        shown = devices;
        caption = t.deviceCheckDevicesCount(devices.length);
      } else if (popular.isNotEmpty) {
        shown = popular;
        caption = t.deviceCheckPopularCount(popular.length);
      } else {
        shown = devices.take(DeviceCheckPage.collapsedCount).toList();
        caption = t.deviceCheckDevicesCount(devices.length);
      }
      out.addAll([
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: margin,
          child: DeviceBrandGroup(
            key: ValueKey('group-$id'),
            title: names[id] ?? id,
            caption: caption,
            devices: shown,
            currentDeviceId: currentId,
            onTap: _open,
            onShowAll: shown.length < devices.length
                ? () => setState(() => _brand = id)
                : null,
          ),
        ),
      ]);
    }
    return out;
  }
}
