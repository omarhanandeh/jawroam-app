// Placeholder pages for every MVP route until each screen is built.
//
// They show the screen number from PLAN §1.1 and the location, which aren't
// user-facing text, so they need no translations.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config_provider.dart';
import '../core/session/session_provider.dart';
import '../core/widgets/app_top_bar.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

/// A screen that isn't built yet.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.screen,
    required this.uri,
    this.message,
  });

  /// The screen number, for example `02`.
  final String screen;
  final Uri uri;

  /// An optional (translated) message, for example why login opened.
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: screen),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(uri.toString(), textDirection: TextDirection.ltr),
            if (message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(message!, textAlign: TextAlign.center),
              ),
            // Debug builds only: the route doesn't exist in release.
            if (kDebugMode && screen == '01')
              TextButton(
                onPressed: () => context.push(AppRoutes.devGallery),
                child: const Text('Widget gallery'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Login (10) placeholder: shows why the session ended, when it did.
class LoginPlaceholder extends ConsumerWidget {
  const LoginPlaceholder({super.key, required this.uri});

  final Uri uri;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final session = ref.watch(sessionProvider);
    final message = switch (uri.queryParameters['reason']) {
      'sessionExpired' => t.sessionExpiredMessage,
      'suspended' => session is SessionGuest ? session.message : null,
      _ => null,
    };
    return PlaceholderPage(screen: '10', uri: uri, message: message);
  }
}

/// Splash (00) placeholder: loads the app config and the stored session,
/// then goes to [from] or the Store. T-1.3 builds the real screen.
class SplashPlaceholder extends ConsumerStatefulWidget {
  const SplashPlaceholder({super.key, this.from});

  final String? from;

  @override
  ConsumerState<SplashPlaceholder> createState() => _SplashPlaceholderState();
}

class _SplashPlaceholderState extends ConsumerState<SplashPlaceholder> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await Future.wait([
      ref.read(remoteAppConfigProvider.notifier).load(),
      ref.read(sessionProvider.notifier).restore(),
    ]);
    if (!mounted) return;
    context.go(AppRoutes.safeFrom(widget.from) ?? AppRoutes.store);
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
