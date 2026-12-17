import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

Color? _background(WidgetTester tester) => tester
    .widget<Material>(
      find
          .descendant(
            of: find.byType(CompatBanner),
            matching: find.byType(Material),
          )
          .first,
    )
    .color;

void main() {
  group('CompatBanner', () {
    testWidgets('unknown: the question and "Check" in secondary', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: CompatBanner(
          variant: CompatBannerVariant.unknown,
          deviceName: 'iPhone 15 Pro',
          onCheck: () {},
        ),
      );
      expect(find.text('هل جهازك بيدعم eSIM؟'), findsOneWidget);
      expect(find.text('افحص'), findsOneWidget);
      expect(_background(tester), AppPalette.cyanTint);
      expect(find.byIcon(Symbols.smartphone), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('افحص')).style!.color,
        AppPalette.secondary,
      );
      expect(tester.getSize(find.byType(CompatBanner)).height, 48);
    });

    testWidgets('supported: green, with the device name when known', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: Column(
          children: [
            CompatBanner(
              variant: CompatBannerVariant.supported,
              deviceName: 'iPhone 15 Pro',
              onCheck: () {},
            ),
            CompatBanner(
              variant: CompatBannerVariant.supported,
              deviceName: '  ',
              onCheck: () {},
            ),
          ],
        ),
      );
      expect(find.text('جهازك iPhone 15 Pro بيدعم eSIM'), findsOneWidget);
      expect(find.text('جهازك بيدعم eSIM'), findsOneWidget);
      expect(find.text('فحص جهاز آخر'), findsNWidgets(2));
      expect(_background(tester), AppPalette.successSurface);
    });

    testWidgets('unsupported: amber, in English', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: CompatBanner(
          variant: CompatBannerVariant.unsupported,
          deviceName: 'Galaxy A14',
          onCheck: () {},
        ),
      );
      expect(find.text('Your Galaxy A14 doesn’t support eSIM'), findsOneWidget);
      expect(find.text('Check another device'), findsOneWidget);
      expect(_background(tester), AppPalette.warningSurface);
      expect(find.byIcon(Symbols.warning), findsOneWidget);
    });

    testWidgets('tapping anywhere on it calls onCheck', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: CompatBanner(
          variant: CompatBannerVariant.unknown,
          onCheck: () => taps++,
        ),
      );
      await tester.tap(find.text('هل جهازك بيدعم eSIM؟'));
      await tester.tap(find.text('افحص'));
      expect(taps, 2);
    });

    testWidgets('without onCheck: no link, and not a button', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        child: const CompatBanner(variant: CompatBannerVariant.unknown),
      );
      expect(find.text('افحص'), findsNothing);
      expect(find.byIcon(Symbols.chevron_right), findsNothing);
      expect(
        tester.getSemantics(find.byType(CompatBanner)),
        matchesSemantics(label: 'هل جهازك بيدعم eSIM؟'),
      );
      handle.dispose();
    });

    testWidgets('the chevron points the reading direction', (tester) async {
      // One glyph in both languages: `Icon` mirrors it in RTL. Where it
      // points on screen is checked in chevron_direction_test.dart.
      await pumpWidgetInApp(
        tester,
        child: CompatBanner(
          variant: CompatBannerVariant.unknown,
          onCheck: () {},
        ),
      );
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);

      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: CompatBanner(
          variant: CompatBannerVariant.unknown,
          onCheck: () {},
        ),
      );
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);
    });

    testWidgets('reads as one button with the message and the action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: CompatBanner(
          variant: CompatBannerVariant.unknown,
          onCheck: () {},
        ),
      );
      expect(
        tester.getSemantics(find.byType(CompatBanner)),
        matchesSemantics(
          label: 'Does your phone support eSIM?, Check',
          isButton: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('compat banners, ${locale.languageCode}', (tester) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 290) * goldenPixelRatio;
        void check() {}
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    CompatBanner(
                      variant: CompatBannerVariant.supported,
                      deviceName: 'iPhone 15 Pro',
                      onCheck: check,
                    ),
                    const SizedBox(height: 12),
                    CompatBanner(
                      variant: CompatBannerVariant.unknown,
                      onCheck: check,
                    ),
                    const SizedBox(height: 12),
                    CompatBanner(
                      variant: CompatBannerVariant.unsupported,
                      onCheck: check,
                    ),
                    const SizedBox(height: 12),
                    // No `links.devices_url`: no link.
                    const CompatBanner(variant: CompatBannerVariant.unknown),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/compat_banner_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
