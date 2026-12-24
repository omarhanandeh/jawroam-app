// Where the router lands when a location matches no route, or reading it
// throws (a link with broken percent-encoding, for example): it says so and
// goes to the Store. Without it go_router shows its own English "Page Not
// Found" with a button to `/`, a route this app doesn't have.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/widgets/app_button.dart';
import '../core/widgets/empty_state.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

class NotFoundPage extends StatefulWidget {
  const NotFoundPage({super.key});

  @override
  State<NotFoundPage> createState() => _NotFoundPageState();
}

class _NotFoundPageState extends State<NotFoundPage> {
  @override
  void initState() {
    super.initState();
    // Straight on to the Store; the guards (update required, Splash first)
    // still apply to it. The button is there if this page ever stays.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(AppRoutes.store);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: Symbols.link_off,
              title: t.notFoundTitle,
              subtitle: t.notFoundMessage,
              action: AppButton.primary(
                label: t.checkoutBackToStore,
                onPressed: () => context.go(AppRoutes.store),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
