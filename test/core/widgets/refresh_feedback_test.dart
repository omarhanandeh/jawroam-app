// What pull to refresh does when its load fails: no error leaves
// `refreshOrToast`, and the toast says the page couldn't be refreshed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/refresh_feedback.dart';

import '../../helpers/widget_test_app.dart';

void main() {
  Future<BuildContext> pump(WidgetTester tester, {Locale? locale}) async {
    await pumpWidgetInApp(
      tester,
      locale: locale ?? const Locale('ar'),
      child: const SizedBox(key: ValueKey('here')),
    );
    return tester.element(find.byKey(const ValueKey('here')));
  }

  testWidgets('a refresh that works shows nothing', (tester) async {
    final context = await pump(tester);
    await refreshOrToast(context, () async => 1);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a failure is caught and said in a toast', (tester) async {
    final context = await pump(tester);
    await expectLater(
      refreshOrToast(context, () async => throw StateError('offline')),
      completes,
    );
    await tester.pump();
    expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('in English, and with the page’s own message', (tester) async {
    final context = await pump(tester, locale: const Locale('en'));
    await refreshOrToast(context, () => Future<void>.error('x'));
    await tester.pump();
    expect(
      find.text('We couldn’t refresh this page. Try again in a bit'),
      findsOneWidget,
    );
    await refreshOrToast(
      context,
      () => Future<void>.error('x'),
      message: 'Orders are out of date',
    );
    await tester.pump();
    expect(find.text('Orders are out of date'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('a page that is gone gets no toast and no error', (tester) async {
    final context = await pump(tester);
    final done = refreshOrToast(context, () async {
      await Future<void>.delayed(const Duration(seconds: 1));
      throw StateError('offline');
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await expectLater(done, completes);
  });
}
