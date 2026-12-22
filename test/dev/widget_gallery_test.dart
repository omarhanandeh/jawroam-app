import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/models/order_status.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/status_badge.dart';
import 'package:jawroam_app/core/widgets/whatsapp_fab.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/dev/widget_gallery_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

/// Every route path in [routes], nested ones included (relative as written).
List<String> _paths(List<RouteBase> routes) => [
  for (final route in routes) ...[
    if (route is GoRoute) route.path,
    ..._paths(route.routes),
  ],
];

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// The gallery always has running animations (skeleton pulse, button
/// spinner), so `pumpAndSettle` would never return: pump a fixed time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('route', () {
    test('only exists when dev routes are included (debug builds)', () {
      expect(
        _paths(appRoutes(includeDev: false)),
        isNot(contains('/dev/gallery')),
      );
      expect(_paths(appRoutes(includeDev: true)), contains('/dev/gallery'));
    });

    test('tests run in debug mode, so the default includes it', () {
      expect(_paths(appRoutes()), contains(AppRoutes.devGallery));
    });
  });

  group('page', () {
    Future<TestApp> openGallery(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      final app = await pumpTestApp(tester, config: _config);
      app.router.go(AppRoutes.devGallery);
      await _settle(tester);
      return app;
    }

    testWidgets('opens from a long press on the Store logo in debug builds', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, config: _config);
      expect(app.location, AppRoutes.store);
      await tester.longPress(find.bySemanticsLabel('جوروم'));
      await _settle(tester);
      expect(find.byType(WidgetGalleryPage), findsOneWidget);
    });

    testWidgets('shows every section, in ar and en, without errors', (
      tester,
    ) async {
      final app = await openGallery(tester);
      final list = find.byType(Scrollable).first;

      for (final lang in ['ar', 'en']) {
        expect(app.container.read(localeProvider).languageCode, lang);
        expect(
          Directionality.of(tester.element(find.byType(WidgetGalleryPage))),
          lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        for (final (title, _) in WidgetGalleryPage.sections) {
          await tester.scrollUntilVisible(
            find.text(title),
            300,
            scrollable: list,
          );
          expect(find.text(title), findsOneWidget);
        }
        // Back to the status and WhatsApp section: every status and both
        // cards.
        await tester.scrollUntilVisible(
          find.text('Status badge, WhatsApp'),
          -300,
          scrollable: list,
        );
        await tester.scrollUntilVisible(
          find.byType(WhatsAppSupportCard).last,
          300,
          scrollable: list,
        );
        expect(
          find.byType(StatusBadge),
          findsNWidgets(OrderStatus.values.length + 1),
        );
        expect(find.byType(WhatsAppSupportCard), findsNWidgets(2));
        expect(find.byType(WhatsAppFab), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('galleryLocaleSwitch')));
        await _settle(tester);
        // Reopen the page so the English pass starts at the top.
        app.router.go(AppRoutes.store);
        await _settle(tester);
        app.router.go(AppRoutes.devGallery);
        await _settle(tester);
      }
    });

    testWidgets('sheet, dialog and result screen open in the chosen language', (
      tester,
    ) async {
      final app = await openGallery(tester);
      await tester.tap(find.byKey(const ValueKey('galleryLocaleSwitch')));
      await _settle(tester);
      expect(app.container.read(localeProvider).languageCode, 'en');
      final list = find.byType(Scrollable).first;

      Future<void> tapButton(String label) async {
        final button = find.widgetWithText(AppButton, label);
        await tester.scrollUntilVisible(button, 300, scrollable: list);
        // Centre it, so the floating WhatsApp button doesn't cover it.
        await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
        await _settle(tester);
        await tester.tap(button);
        await _settle(tester);
      }

      await tapButton('Sheet');
      expect(find.text('Where should we send it?'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await _settle(tester);

      await tapButton('Destructive dialog');
      expect(find.text('Log out?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await _settle(tester);

      await tapButton('Success');
      expect(find.text('Purchase complete'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await _settle(tester);
      expect(find.text('Purchase complete'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
