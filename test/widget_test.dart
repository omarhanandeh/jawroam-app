import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/main.dart';

void main() {
  testWidgets('App starts and shows Arabic title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: JawroamApp()));
    await tester.pumpAndSettle();
    expect(find.text('جوروم'), findsWidgets);
  });

  testWidgets('English locale uses the IBM Plex Sans theme', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: JawroamApp(locale: Locale('en'))),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold));
    expect(Theme.of(context).textTheme.bodyMedium?.fontFamily, 'IBM Plex Sans');
    expect(Directionality.of(context), TextDirection.ltr);
  });
}
