import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/app.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        // A new scope each time, like an app restart.
        key: UniqueKey(),
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const JawroamApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  BuildContext home(WidgetTester tester) =>
      tester.element(find.byType(HomePlaceholder));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('starts in Arabic, right to left', (tester) async {
    await pumpApp(tester);
    final context = home(tester);
    expect(find.text('جوروم'), findsWidgets);
    expect(Localizations.localeOf(context), const Locale('ar'));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(
      Theme.of(context).textTheme.bodyMedium?.fontFamily,
      'IBM Plex Sans Arabic',
    );
  });

  testWidgets('switching to English changes direction at once and survives '
      'a restart', (tester) async {
    await pumpApp(tester);
    final container = ProviderScope.containerOf(home(tester));
    await container.read(localeProvider.notifier).setLocale(const Locale('en'));
    await tester.pumpAndSettle();

    var context = home(tester);
    expect(find.text('Jawroam'), findsWidgets);
    expect(Directionality.of(context), TextDirection.ltr);
    expect(Theme.of(context).textTheme.bodyMedium?.fontFamily, 'IBM Plex Sans');

    await pumpApp(tester);
    context = home(tester);
    expect(Localizations.localeOf(context), const Locale('en'));
    expect(Directionality.of(context), TextDirection.ltr);
  });
}
