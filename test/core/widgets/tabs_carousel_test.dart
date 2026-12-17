import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/promo_carousel.dart';
import 'package:jawroam_app/core/widgets/underline_tabs.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

/// An image that never finishes loading, so slides keep their fallback.
class _PendingImage extends ImageProvider<_PendingImage> {
  const _PendingImage();

  @override
  Future<_PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_PendingImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

/// A 1×1 PNG.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

List<PromoSlide> _slides(List<String> titles, {List<String>? taps}) => [
  for (final title in titles)
    PromoSlide(
      imageUrl: 'https://jawroam.com/storage/banners/$title.jpg',
      title: title,
      onTap: taps == null ? null : () => taps.add(title),
    ),
];

/// The active dot is the 20px-wide one (26px with its 3px margins).
int _activeDot(WidgetTester tester, int count) {
  for (var i = 0; i < count; i++) {
    final size = tester.getSize(find.byKey(ValueKey('promoDot$i')));
    if (size.width == 20 + 6) return i;
  }
  return -1;
}

Future<void> _pumpCarousel(
  WidgetTester tester,
  List<PromoSlide> slides, {
  Locale locale = const Locale('en'),
  bool tickers = true,
}) => pumpWidgetInApp(
  tester,
  locale: locale,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: TickerMode(
      enabled: tickers,
      child: PromoCarousel(slides: slides),
    ),
  ),
);

void main() {
  setUp(() => promoImageProvider = (_) => const _PendingImage());
  tearDown(() => promoImageProvider = CachedNetworkImageProvider.new);

  group('UnderlineTabs', () {
    Future<List<int>> pumpTabs(
      WidgetTester tester, {
      int selected = 0,
      Locale locale = const Locale('en'),
    }) async {
      final taps = <int>[];
      await pumpWidgetInApp(
        tester,
        locale: locale,
        child: SizedBox(
          width: 360,
          child: UnderlineTabs(
            labels: const ['Countries', 'Regions', 'Global'],
            selected: selected,
            onChanged: taps.add,
          ),
        ),
      );
      return taps;
    }

    Rect indicatorRect(WidgetTester tester) => tester.getRect(
      find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == AppPalette.secondary,
      ),
    );

    testWidgets('tapping another tab reports its index; the active one '
        'does nothing', (tester) async {
      final taps = await pumpTabs(tester, selected: 1);
      await tester.tap(find.text('Global'));
      await tester.tap(find.text('Regions'));
      await tester.tap(find.text('Countries'));
      expect(taps, [2, 0]);
    });

    testWidgets('the active tab is bold primary with the underline under '
        'it', (tester) async {
      await pumpTabs(tester, selected: 1);
      await tester.pumpAndSettle();
      final active = tester.widget<RichText>(
        find.descendant(
          of: find.text('Regions'),
          matching: find.byType(RichText),
        ),
      );
      expect(active.text.style!.fontWeight, FontWeight.w700);
      expect(active.text.style!.color, AppPalette.primary);
      final inactive = tester.widget<RichText>(
        find.descendant(
          of: find.text('Global'),
          matching: find.byType(RichText),
        ),
      );
      expect(inactive.text.style!.fontWeight, FontWeight.w600);
      expect(inactive.text.style!.color, AppPalette.textMuted);

      final line = indicatorRect(tester);
      expect(line.height, UnderlineTabs.indicatorHeight);
      expect(line.width, closeTo(120, 0.01));
      expect(
        line.center.dx,
        closeTo(tester.getCenter(find.text('Regions')).dx, 0.5),
      );
      // 48, not the frames' 44: the minimum touch target (T-R.4).
      expect(tester.getSize(find.byType(UnderlineTabs)).height, 48);
    });

    testWidgets('in Arabic the first tab is on the right', (tester) async {
      await pumpTabs(tester, locale: const Locale('ar'));
      await tester.pumpAndSettle();
      final first = tester.getCenter(find.text('Countries')).dx;
      final last = tester.getCenter(find.text('Global')).dx;
      expect(first, greaterThan(last));
      expect(indicatorRect(tester).center.dx, closeTo(first, 0.5));
    });

    testWidgets('screen readers hear which tab is selected', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTabs(tester);
      expect(
        tester.getSemantics(find.text('Countries')),
        matchesSemantics(
          label: 'Countries',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: false,
        ),
      );
      expect(
        tester.getSemantics(find.text('Regions')),
        matchesSemantics(
          label: 'Regions',
          isButton: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      handle.dispose();
    });
  });

  group('PromoCarousel', () {
    testWidgets('slides are 88% wide with a 12px gap, 96px high, and the '
        'next one peeks in', (tester) async {
      await _pumpCarousel(tester, _slides(['A', 'B', 'C']));
      final carousel = tester.getRect(find.byType(PageView));
      final first = tester.getRect(find.byType(ClipRRect).first);
      expect(first.height, PromoCarousel.height);
      expect(first.width, closeTo(carousel.width * 0.88, 0.01));
      expect(first.left, carousel.left);
      final second = tester.getRect(find.byType(ClipRRect).at(1));
      expect(second.left - first.right, closeTo(12, 0.01));
    });

    testWidgets('in Arabic the slides run right to left', (tester) async {
      await _pumpCarousel(
        tester,
        _slides(['A', 'B', 'C']),
        locale: const Locale('ar'),
      );
      final carousel = tester.getRect(find.byType(PageView));
      final first = tester.getRect(find.byType(ClipRRect).first);
      final second = tester.getRect(find.byType(ClipRRect).at(1));
      expect(first.right, carousel.right);
      expect(second.right, lessThan(first.left));
    });

    testWidgets('advances every 5 seconds and wraps around', (tester) async {
      await _pumpCarousel(tester, _slides(['A', 'B', 'C']));
      expect(_activeDot(tester, 3), 0);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 1);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 0);
    });

    testWidgets('a finger on it pauses it; it waits a full interval after '
        'the finger lifts', (tester) async {
      await _pumpCarousel(tester, _slides(['A', 'B', 'C']));
      await tester.pump(const Duration(seconds: 4));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PageView)),
      );
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 0);

      await gesture.up();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 0);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 1);
    });

    testWidgets('swiping moves the dots', (tester) async {
      await _pumpCarousel(tester, _slides(['A', 'B', 'C']));
      await tester.fling(find.byType(PageView), const Offset(-200, 0), 1000);
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 3), 1);
    });

    testWidgets('does not advance while its tab is hidden', (tester) async {
      await _pumpCarousel(tester, _slides(['A', 'B']), tickers: false);
      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();
      expect(_activeDot(tester, 2), 0);
    });

    testWidgets('one slide: no dots and no auto-advance', (tester) async {
      await _pumpCarousel(tester, _slides(['A']));
      expect(find.byKey(const ValueKey('promoDot0')), findsNothing);
      await tester.pump(const Duration(seconds: 12));
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('no slides: nothing', (tester) async {
      await _pumpCarousel(tester, const []);
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('tapping a slide calls its onTap', (tester) async {
      final taps = <String>[];
      await _pumpCarousel(tester, _slides(['A', 'B'], taps: taps));
      // The title is under the ink layer: tap the slide itself.
      await tester.tap(find.byType(ClipRRect).first);
      expect(taps, ['A']);
    });

    testWidgets('the fallback shows the title until the image loads', (
      tester,
    ) async {
      promoImageProvider = (_) => MemoryImage(_pixel);
      await _pumpCarousel(tester, _slides(['A']));
      expect(find.text('A'), findsOneWidget);
      await pumpUntilPainted(tester);
      expect(find.text('A'), findsNothing);
      expect(find.byType(RawImage), findsOneWidget);
    });

    testWidgets('a slide reads as a button with its title and position', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpCarousel(tester, _slides(['Turkey deals', 'B'], taps: []));
      expect(find.bySemanticsLabel('Turkey deals, 1 of 2'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Turkey deals, 1 of 2')),
        matchesSemantics(
          label: 'Turkey deals, 1 of 2',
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
      final ar = locale.languageCode == 'ar';
      testWidgets('tabs and carousel, ${locale.languageCode}', (tester) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 300) * goldenPixelRatio;
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    PromoCarousel(
                      slides: _slides(
                        ar
                            ? [
                                'خصم 20% على أول شريحة',
                                'باقة أوروبا الموحّدة',
                                'مسافر للخليج؟',
                              ]
                            : [
                                '20% off your first eSIM',
                                'One plan for all of Europe',
                                'Travelling to the Gulf?',
                              ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    UnderlineTabs(
                      labels: ar
                          ? const ['دول', 'مناطق', 'عالمية']
                          : const ['Countries', 'Regions', 'Global'],
                      selected: 0,
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 16),
                    UnderlineTabs(
                      labels: ar
                          ? const ['باقات البيانات', 'غير محدودة']
                          : const ['Data plans', 'Unlimited'],
                      selected: 1,
                      onChanged: (_) {},
                    ),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/tabs_carousel_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
