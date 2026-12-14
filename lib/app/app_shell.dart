// The tab scaffold: المتجر | شرائحي | حسابي (PLAN §1.2).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../l10n/app_localizations.dart';

/// Hosts the three tabs, each with its own navigation stack.
///
/// The tab bar is a plain [NavigationBar] until `AppBottomTabBar` (T-0.16).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        // Tapping the current tab again returns to its root.
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          NavigationDestination(
            icon: const Icon(Symbols.storefront),
            selectedIcon: const Icon(Symbols.storefront, fill: 1),
            label: t.tabStore,
          ),
          NavigationDestination(
            icon: const Icon(Symbols.sim_card),
            selectedIcon: const Icon(Symbols.sim_card, fill: 1),
            label: t.tabEsims,
          ),
          NavigationDestination(
            icon: const Icon(Symbols.person),
            selectedIcon: const Icon(Symbols.person, fill: 1),
            label: t.tabAccount,
          ),
        ],
      ),
    );
  }
}
