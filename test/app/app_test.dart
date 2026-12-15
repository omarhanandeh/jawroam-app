import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/features/store/presentation/store_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

void main() {
  BuildContext page(WidgetTester tester) =>
      tester.element(find.byType(StorePage));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('starts in Arabic, right to left', (tester) async {
    final app = await pumpTestApp(tester);
    expect(app.location, '/store');
    final context = page(tester);
    expect(find.text('المتجر'), findsOneWidget);
    expect(Localizations.localeOf(context), const Locale('ar'));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(
      Theme.of(context).textTheme.bodyMedium?.fontFamily,
      'IBM Plex Sans Arabic',
    );
  });

  testWidgets('switching to English changes direction at once and survives '
      'a restart', (tester) async {
    final app = await pumpTestApp(tester);
    await app.container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en'));
    await tester.pumpAndSettle();

    var context = page(tester);
    expect(find.text('Store'), findsOneWidget);
    expect(Directionality.of(context), TextDirection.ltr);
    expect(Theme.of(context).textTheme.bodyMedium?.fontFamily, 'IBM Plex Sans');

    await pumpTestApp(tester);
    context = page(tester);
    expect(Localizations.localeOf(context), const Locale('en'));
    expect(Directionality.of(context), TextDirection.ltr);
  });
}
