import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/app/not_found_page.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';

void main() {
  Future<GoRouter> pump(WidgetTester tester, Locale locale) async {
    final router = GoRouter(
      initialLocation: '/nowhere',
      errorBuilder: (_, _) => const NotFoundPage(),
      routes: [GoRoute(path: '/store', builder: (_, _) => const Text('STORE'))],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: locale,
        theme: AppTheme.light(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    return router;
  }

  testWidgets('says the page is missing, in the app language, then opens the '
      'Store', (tester) async {
    await pump(tester, const Locale('ar'));
    expect(find.text('ما لقينا هالصفحة'), findsOneWidget);
    expect(find.text('ارجع للمتجر'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('STORE'), findsOneWidget);
    expect(find.byType(NotFoundPage), findsNothing);
  });

  testWidgets('English', (tester) async {
    await pump(tester, const Locale('en'));
    expect(find.text('We couldn’t find this page'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('STORE'), findsOneWidget);
  });
}
