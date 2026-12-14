// The tab scaffold: المتجر | شرائحي | حسابي (PLAN §1.2).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/widgets/app_bottom_tab_bar.dart';
import '../l10n/app_localizations.dart';

/// Hosts the three tabs, each with its own navigation stack.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomTabBar(
        currentIndex: navigationShell.currentIndex,
        // Tapping the current tab again returns to its root.
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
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
