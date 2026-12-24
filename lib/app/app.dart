// The root widget: theme, language and router.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/diagnostics/crash_context.dart';
import '../core/locale/locale_provider.dart';
import '../core/push/push_controller.dart';
import '../core/theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'safe_route_parser.dart';

/// The app. Its locale, and so its theme and text direction, follow
/// [localeProvider].
class JawroamApp extends ConsumerWidget {
  const JawroamApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    // Push notifications: registration, channels and taps (Phase 6).
    ref.watch(pushControllerProvider);
    // Crash reports' locale, route and user id (real-API builds only).
    ref.watch(crashContextProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(locale),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
      // The router's own parts, with its parser wrapped so a link that
      // can't be decoded opens the Store (safe_route_parser.dart).
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: SafeRouteInformationParser(
        router.routeInformationParser,
      ),
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: router.backButtonDispatcher,
    );
  }
}
