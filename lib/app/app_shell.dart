// The tab scaffold: المتجر | شرائحي | حسابي (PLAN §1.2).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/widgets/app_bottom_tab_bar.dart';
import '../features/esims/presentation/esims_controller.dart';
import '../l10n/app_localizations.dart';

/// Hosts the three tabs, each with its own navigation stack.
///
/// Opening شرائحي, by its tab or by a link, reads the orders list again
/// (it keeps the orders on screen meanwhile): the tab stays alive behind
/// the others, so it would otherwise show what it loaded the first time.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// The index of شرائحي.
  static const int esimsTab = 1;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    final index = widget.navigationShell.currentIndex;
    if (index == AppShell.esimsTab &&
        old.navigationShell.currentIndex != index) {
      _reloadEsims();
    }
  }

  void _reloadEsims() {
    if (!ref.read(esimsControllerProvider.exists)) return;
    // After this frame: the tab switch is being built now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(esimsControllerProvider.notifier).reload());
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final shell = widget.navigationShell;
    return Scaffold(
      body: shell,
      bottomNavigationBar: AppBottomTabBar(
        currentIndex: shell.currentIndex,
        // Tapping the current tab again returns to its root.
        onTap: (index) {
          final again = index == shell.currentIndex;
          shell.goBranch(index, initialLocation: again);
          if (again && index == AppShell.esimsTab) _reloadEsims();
        },
        // Icons as in Stitch 11, 11.1 and 11.6.
        items: [
          AppTabItem(icon: Symbols.travel_explore, label: t.tabStore),
          AppTabItem(icon: Symbols.sim_card, label: t.tabEsims),
          AppTabItem(icon: Symbols.person, label: t.tabAccount),
        ],
      ),
    );
  }
}
