import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/network/dio_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/device_info.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final clientInfo = await loadClientInfo();
  runApp(
    ProviderScope(
      overrides: [clientInfoProvider.overrideWithValue(clientInfo)],
      child: const JawroamApp(),
    ),
  );
}

class JawroamApp extends StatelessWidget {
  const JawroamApp({super.key, this.locale = const Locale('ar')});

  /// The app's locale. T-0.12 replaces this with the locale provider.
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
      home: const HomePlaceholder(),
    );
  }
}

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
