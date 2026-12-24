import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../helpers/fake_web_engine.dart';
import '../../helpers/golden.dart';
import '../../helpers/network_stubs.dart';

final _terms = Uri.parse('https://jawroam.com/ar/terms');

/// The progress bar's fill, as a share of the track.
double _fill(WidgetTester tester) => tester
    .widget<AnimatedFractionallySizedBox>(
      find.descendant(
        of: find.byKey(const ValueKey('webViewProgress')),
        matching: find.byType(AnimatedFractionallySizedBox),
      ),
    )
    .widthFactor!;

double _barOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byKey(const ValueKey('webViewProgress')),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

Future<void> _pump(
  WidgetTester tester, {
  Uri? url,
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    goldenApp(
      AppWebViewPage(title: 'الشروط والأحكام', url: url ?? _terms),
      locale: locale,
    ),
  );
}

void main() {
  testWidgets('loads the URL under a bar with the title and close', (
    tester,
  ) async {
    stubNetworkImages();
    await _pump(tester);
    expect(FakeWebEngine.last.loads, [_terms]);
    expect(find.text('الشروط والأحكام'), findsOneWidget);
    expect(find.byIcon(Symbols.close), findsOneWidget);
    expect(find.byTooltip('إغلاق'), findsOneWidget);
    expect(find.byKey(const ValueKey('fakeWebContent')), findsOneWidget);
    // No back arrow: the page closes.
    expect(find.byIcon(Symbols.arrow_back), findsNothing);
    final bar = tester.getRect(find.byKey(const ValueKey('webViewProgress')));
    expect(bar.height, AppWebViewPage.progressHeight);
  });

  testWidgets('the progress bar follows the page, then fades out', (
    tester,
  ) async {
    stubNetworkImages();
    await _pump(tester);
    expect(_fill(tester), 0.1, reason: 'a small start before any report');
    expect(_barOpacity(tester), 1);

    FakeWebEngine.last.callbacks.onProgress(40);
    await tester.pump();
    expect(_fill(tester), 0.4);

    FakeWebEngine.last.callbacks.onProgress(100);
    FakeWebEngine.last.callbacks.onLoaded();
    await tester.pumpAndSettle();
    expect(_barOpacity(tester), 0);
    // It keeps its place, so the page doesn't move.
    expect(
      tester.getRect(find.byKey(const ValueKey('webViewProgress'))).height,
      AppWebViewPage.progressHeight,
    );
  });

  testWidgets('a failed load shows the 10.4b error, and retry loads again', (
    tester,
  ) async {
    stubNetworkImages();
    await _pump(tester);
    FakeWebEngine.last.callbacks.onError();
    await tester.pumpAndSettle();

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.byIcon(Symbols.wifi_off), findsOneWidget);
    expect(find.text('ما قدرنا نفتح الصفحة'), findsOneWidget);
    expect(
      find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('fakeWebContent')), findsNothing);
    expect(_barOpacity(tester), 0);

    await tester.tap(find.text('جرّب مرة ثانية'));
    await tester.pumpAndSettle();
    expect(FakeWebEngine.last.loads, [_terms, _terms]);
    expect(find.byType(ErrorView), findsNothing);
    expect(find.byKey(const ValueKey('fakeWebContent')), findsOneWidget);
    expect(_barOpacity(tester), 1);
  });

  testWidgets('a new URL loads in the same page', (tester) async {
    stubNetworkImages();
    await _pump(tester);
    final engine = FakeWebEngine.last;
    final english = Uri.parse('https://jawroam.com/en/terms');
    await _pump(tester, url: english);
    expect(FakeWebEngine.all, hasLength(1));
    expect(engine.loads, [_terms, english]);
  });

  testWidgets('close pops the page, and the engine is released', (
    tester,
  ) async {
    stubNetworkImages();
    await tester.pumpWidget(
      goldenApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AppWebViewPage(title: 'T', url: _terms),
              ),
            ),
            child: const Text('open'),
          ),
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppWebViewPage), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AppWebViewPage), findsNothing);
    expect(FakeWebEngine.last.disposed, isTrue);
  });

  testWidgets('links that leave the page open outside the app', (tester) async {
    stubNetworkImages();
    final opened = <(Uri, LaunchMode)>[];
    await tester.pumpWidget(
      goldenApp(
        AppWebViewPage(
          title: 'T',
          url: _terms,
          launcher: (uri, mode) async {
            opened.add((uri, mode));
            return true;
          },
        ),
        locale: const Locale('en'),
      ),
    );
    final wa = Uri.parse('https://wa.me/962790000000');
    FakeWebEngine.last.callbacks.onExternalLink(wa);
    await tester.pump();
    expect(opened, [(wa, LaunchMode.externalApplication)]);
    // Only web pages, WhatsApp, calls and emails, whatever the engine says.
    FakeWebEngine.last.callbacks.onExternalLink(Uri.parse('evilapp://open'));
    FakeWebEngine.last.callbacks.onExternalLink(Uri.parse('sms:+962790000000'));
    await tester.pump();
    expect(opened, hasLength(1));
    // The page stays, with its bar.
    expect(FakeWebEngine.last.loads, [_terms]);
    expect(find.text('T'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
  });

  testWidgets('works in English', (tester) async {
    stubNetworkImages();
    await _pump(tester, locale: const Locale('en'));
    FakeWebEngine.last.callbacks.onError();
    await tester.pumpAndSettle();
    expect(find.text("Couldn't open the page"), findsOneWidget);
  });
}
