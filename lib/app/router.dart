// The app's routes. T-0.14 replaces this with the full router, shell and
// guards.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';

/// The app's [GoRouter].
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomePlaceholder()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// A placeholder home until the shell exists (T-0.14).
class HomePlaceholder extends StatelessWidget {
  const HomePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(t.appTitle)),
      body: Center(child: Text(t.appTitle)),
    );
  }
}
