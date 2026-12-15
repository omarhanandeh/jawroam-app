import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/glass_chip.dart';
import 'package:jawroam_app/core/widgets/hero_strip.dart';
import 'package:jawroam_app/core/widgets/info_chip.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

/// The Stitch 02 photo (Istanbul at dusk).
final _photo = File('test/fixtures/hero_photo.jpg').readAsBytesSync();

/// The Turkey flag from Stitch 02.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

const _operators = ['Turkcell', 'Vodafone', 'Türk Telekom'];

HeroStrip _country({String? imageUrl = 'https://x/turkey.jpg'}) => HeroStrip(
  name: 'تركيا',
  nameAlt: 'Turkey',
  imageUrl: imageUrl,
  flagUrl: 'https://x/flags/tr.svg',
  flagCode: 'TR',
  operators: _operators,
  chips: const [
    GlassChip(label: 'تبدأ عند أول استخدام', dot: AppPalette.success),
    GlassChip(label: '4G/5G', ltr: true),
  ],
);

HeroStrip _region({String? imageUrl}) => HeroStrip(
  name: 'أوروبا',
  nameAlt: 'Europe',
  imageUrl: imageUrl,
  icon: FlagAvatar.regionIcon,
  operators: const ['Vodafone'],
  countriesCount: 34,
  chips: const [GlassChip(label: '4G/5G', ltr: true)],
);

void main() {
  setUp(() {
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    heroImageProvider = (_) => MemoryImage(_photo);
  });
  tearDown(() {
    flagSvgLoader = SvgNetworkLoader.new;
    heroImageProvider = CachedNetworkImageProvider.new;
  });

  group('HeroStrip', () {
    testWidgets('a country: names, operators, chips, 140px high', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: _country());
      expect(find.text('تركيا'), findsOneWidget);
      expect(find.textContaining('Turkey'), findsOneWidget);
      expect(
        find.textContaining('Turkcell • Vodafone • Türk Telekom'),
        findsOneWidget,
      );
      expect(find.byIcon(Symbols.signal_cellular_alt), findsOneWidget);
      expect(find.text('تبدأ عند أول استخدام'), findsOneWidget);
      expect(find.text('4G/5G'), findsOneWidget);
      expect(find.byType(FlagAvatar), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.getSize(find.byType(HeroStrip)).height, HeroStrip.height);
    });

    testWidgets('a region: the icon and the country count, no operators', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: _region());
      expect(find.text('34 دولة بشريحة وحدة'), findsOneWidget);
      expect(find.textContaining('Vodafone'), findsNothing);
      expect(find.byIcon(FlagAvatar.regionIcon), findsOneWidget);
      expect(find.byType(FlagAvatar), findsNothing);

      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: _region(),
      );
      expect(find.text('34 countries on one eSIM'), findsOneWidget);
    });

    testWidgets('without an image: the navy gradient, no photo', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: _country(imageUrl: '  '));
      expect(find.byType(Image), findsNothing);
      final box = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(HeroStrip),
              matching: find.byType(Container),
            )
            .first,
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.gradient, AppPalette.navyGradient);
    });

    testWidgets('a photo that fails to load leaves the gradient', (
      tester,
    ) async {
      heroImageProvider = (_) => MemoryImage(Uint8List.fromList([1, 2, 3]));
      await pumpWidgetInApp(tester, child: _country());
      await pumpUntilPainted(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('تركيا'), findsOneWidget);
    });

    testWidgets('no operators and no count: no second line', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const HeroStrip(name: 'تركيا', flagCode: 'TR'),
      );
      expect(find.byIcon(Symbols.signal_cellular_alt), findsNothing);
      expect(find.byType(Wrap), findsNothing);
      // The emoji flag stands in for the missing flag_url.
      expect(find.text('🇹🇷'), findsOneWidget);
    });

    testWidgets('the alternate name is left out when it repeats the name', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: const HeroStrip(name: 'Turkey', nameAlt: 'Turkey'),
      );
      expect(find.textContaining('Turkey'), findsOneWidget);
    });

    testWidgets('the operators read as "Networks: …"', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: _country(),
      );
      expect(
        find.bySemanticsLabel('Networks: Turkcell • Vodafone • Türk Telekom'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('grows with large text instead of overflowing', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 2,
          maxScaleFactor: 2,
          child: _country(),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(HeroStrip)).height,
        greaterThan(HeroStrip.height),
      );
    });

    testWidgets('the gradient is darkest on the start side', (tester) async {
      await pumpWidgetInApp(tester, child: _country());
      final overlay = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(HeroStrip),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((b) => (b.decoration as BoxDecoration).gradient)
          .whereType<LinearGradient>()
          .where((g) => g != AppPalette.navyGradient)
          .single;
      expect(overlay.begin, AlignmentDirectional.centerStart);
      expect(overlay.colors.first.a, closeTo(0.85, 0.01));
      expect(overlay.colors.last.a, closeTo(0.30, 0.01));
    });
  });

  group('GlassChip', () {
    testWidgets('white text on white 15%, with an optional dot', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const Column(
          children: [
            GlassChip(label: 'تبدأ عند أول استخدام', dot: AppPalette.success),
            GlassChip(label: '4G/5G', ltr: true),
          ],
        ),
      );
      final text = tester.widget<Text>(find.text('تبدأ عند أول استخدام'));
      expect(text.style!.color, AppPalette.surface);
      expect(text.style!.fontSize, 11);
      expect(
        tester.widget<Text>(find.text('4G/5G')).textDirection,
        TextDirection.ltr,
      );
      final dots = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(GlassChip),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                (w.decoration as BoxDecoration?)?.shape == BoxShape.circle,
          ),
        ),
      );
      expect(dots, hasLength(1));
    });
  });

  group('InfoChip', () {
    testWidgets('muted 12/600 on surfaceLow, LTR values', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoChip(label: '5 GB', ltr: true),
            InfoChip(label: '15 يوم', icon: Symbols.schedule),
          ],
        ),
      );
      final gb = tester.widget<Text>(find.text('5 GB'));
      expect(gb.textDirection, TextDirection.ltr);
      expect(gb.style!.color, AppPalette.textMuted);
      expect(gb.style!.fontWeight, FontWeight.w600);
      expect(find.byIcon(Symbols.schedule), findsOneWidget);
      final box = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(InfoChip),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((box.decoration! as BoxDecoration).color, AppPalette.surfaceLow);
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('hero strips and chips, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 680) * goldenPixelRatio;
        final en = locale.languageCode == 'en';
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 02, with a photo.
                    HeroStrip(
                      name: en ? 'Turkey' : 'تركيا',
                      nameAlt: en ? 'تركيا' : 'Turkey',
                      imageUrl: 'https://x/turkey.jpg',
                      flagUrl: 'https://x/flags/tr.svg',
                      operators: _operators,
                      chips: [
                        GlassChip(
                          label: en
                              ? 'Starts on first use'
                              : 'تبدأ عند أول استخدام',
                          dot: AppPalette.success,
                        ),
                        const GlassChip(label: '4G/5G', ltr: true),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 03, with a photo.
                    HeroStrip(
                      name: en ? 'Europe' : 'أوروبا',
                      nameAlt: en ? 'أوروبا' : 'Europe',
                      imageUrl: 'https://x/europe.jpg',
                      icon: FlagAvatar.regionIcon,
                      countriesCount: 34,
                      // Packages that start on install: no first-use chip.
                      chips: const [GlassChip(label: '4G/5G', ltr: true)],
                    ),
                    const SizedBox(height: 12),
                    // Global, without a photo.
                    HeroStrip(
                      name: en ? 'Global' : 'عالمية',
                      nameAlt: en ? 'عالمية' : 'Global',
                      icon: FlagAvatar.globalIcon,
                      countriesCount: 120,
                      chips: const [GlassChip(label: '4G/5G', ltr: true)],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const InfoChip(label: '5 GB', ltr: true),
                        const SizedBox(width: 6),
                        InfoChip(label: en ? '15 days' : '15 يوم'),
                        const SizedBox(width: 6),
                        InfoChip(
                          label: en ? '9 days left' : 'متبقي 9 أيام',
                          icon: Symbols.schedule,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        await pumpUntilPainted(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/hero_chips_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
