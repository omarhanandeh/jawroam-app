import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/widgets/destination_row.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/features/store/domain/destination.dart';
import 'package:jawroam_app/features/store/presentation/widgets/destination_tile.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

/// Turkey's flag, from the Stitch 02 frame.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

String _tricolour(String a, String b, String c) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3 2">'
    '<rect width="3" height="2" fill="$b"/>'
    '<rect width="3" height="0.67" fill="$a"/>'
    '<rect y="1.33" width="3" height="0.67" fill="$c"/></svg>';

/// Local flags instead of the network.
final _flags = <String, String>{
  'tr': _turkeySvg,
  'ae': _tricolour('#00732F', '#FFFFFF', '#000000'),
  'eg': _tricolour('#CE1126', '#FFFFFF', '#000000'),
  'jo': _tricolour('#000000', '#FFFFFF', '#007A3D'),
  'ba':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 8">'
      '<rect width="16" height="8" fill="#002395"/>'
      '<polygon points="4.24,0 12.24,0 12.24,8" fill="#FECB00"/></svg>',
};

String _flagUrl(String code) => 'https://jawroam.com/storage/flags/$code.svg';

Destination _country(
  String code,
  String name, {
  num from = 2.5,
  bool popular = false,
  bool withFlag = true,
}) => Destination(
  id: code.hashCode,
  type: DestinationType.country,
  code: code.toUpperCase(),
  slug: code,
  name: name,
  flagUrl: withFlag ? _flagUrl(code) : null,
  imageUrl: null,
  countriesCount: null,
  fromPrice: Money(from, 'JOD'),
  isPopular: popular,
);

Destination _region(String name, int count, {bool global = false}) =>
    Destination(
      id: name.hashCode,
      type: global ? DestinationType.global : DestinationType.region,
      code: global ? 'GL-$count' : 'EU-$count',
      slug: name,
      name: name,
      flagUrl: null,
      imageUrl: null,
      countriesCount: count,
      fromPrice: const Money(6, 'JOD'),
      isPopular: false,
    );

void main() {
  setUp(() {
    flagSvgLoader = (url) {
      final code = Uri.parse(url).pathSegments.last.split('.').first;
      // An unknown flag fails while loading, like a broken download.
      return SvgStringLoader(_flags[code] ?? '<not svg');
    };
  });
  tearDown(() => flagSvgLoader = SvgNetworkLoader.new);

  group('FlagAvatar', () {
    test('emojiFor turns an ISO code into a flag emoji', () {
      expect(FlagAvatar.emojiFor('TR'), '🇹🇷');
      expect(FlagAvatar.emojiFor(' jo '), '🇯🇴');
      expect(FlagAvatar.emojiFor('EU-42'), isNull);
      expect(FlagAvatar.emojiFor(''), isNull);
      expect(FlagAvatar.emojiFor(null), isNull);
    });

    testWidgets('draws the SVG at url', (tester) async {
      await pumpWidgetInApp(tester, child: FlagAvatar(url: _flagUrl('tr')));
      expect(find.byType(SvgPicture), findsOneWidget);
      final box = tester.getSize(find.byType(FlagAvatar));
      expect(box, const Size(FlagSize.md, FlagSize.md));
    });

    testWidgets('falls back to the emoji flag when there is no url', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: const FlagAvatar(code: 'JO'));
      expect(find.text('🇯🇴'), findsOneWidget);
      expect(find.byType(SvgPicture), findsNothing);
    });

    testWidgets('falls back to the emoji flag when the image fails', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: FlagAvatar(url: _flagUrl('xx'), code: 'XX'),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(find.text('🇽🇽'), findsOneWidget);
    });

    testWidgets('shows an icon without a flag or code', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const FlagAvatar(icon: FlagAvatar.globalIcon, size: 36),
      );
      expect(find.byIcon(Symbols.language), findsOneWidget);
      expect(tester.getSize(find.byType(FlagAvatar)), const Size(36, 36));
    });

    testWidgets('destinationFlag: regions and global get an icon', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: Column(
          children: [
            destinationFlag(_region('أوروبا', 42)),
            destinationFlag(_region('عالمي', 120, global: true)),
            destinationFlag(_country('tr', 'تركيا')),
            destinationFlag(_country('jo', 'الأردن', withFlag: false)),
          ],
        ),
      );
      expect(find.byIcon(Symbols.public), findsOneWidget);
      expect(find.byIcon(Symbols.language), findsOneWidget);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('🇯🇴'), findsOneWidget);
    });
  });

  group('FlagStack', () {
    const seven = [
      (url: null, code: 'DE'),
      (url: null, code: 'FR'),
      (url: null, code: 'IT'),
      (url: null, code: 'ES'),
      (url: null, code: 'GB'),
      (url: null, code: 'NL'),
      (url: null, code: 'AT'),
    ];

    testWidgets('shows five overlapping flags and "+N"', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const FlagStack(flags: seven, total: 34),
      );
      expect(find.byType(FlagAvatar), findsNWidgets(5));
      expect(find.text('+29'), findsOneWidget);
      // Five 24px flags, each 8px over the previous one.
      final stack = tester.getSize(find.byType(Stack).first);
      expect(stack.width, 24 + 16 * 4);
    });

    testWidgets('counts the flags when total is missing; no "+0"', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const Column(
          children: [
            FlagStack(flags: seven),
            FlagStack(flags: [(url: null, code: 'DE')], total: 1),
          ],
        ),
      );
      expect(find.text('+2'), findsOneWidget);
      expect(find.textContaining('+0'), findsNothing);
    });

    testWidgets('starts from the right in Arabic', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const FlagStack(flags: seven, total: 34),
      );
      final first = tester.getCenter(find.text('🇩🇪'));
      final second = tester.getCenter(find.text('🇫🇷'));
      expect(first.dx, greaterThan(second.dx));
    });
  });

  group('DestinationRow', () {
    testWidgets('shows the name, "من" and the price, and taps', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: DestinationTile(
          destination: _country('tr', 'تركيا'),
          onTap: () => taps++,
        ),
      );
      expect(find.text('تركيا'), findsOneWidget);
      expect(find.text('من'), findsOneWidget);
      expect(find.textContaining('2.50'), findsOneWidget);
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);
      expect(tester.getSize(find.byType(DestinationRow)).height, 64);

      await tester.tap(find.byType(DestinationRow));
      expect(taps, 1);
    });

    testWidgets('in English the chevron points right', (tester) async {
      // One glyph in both languages: `Icon` mirrors it in RTL. Where it
      // points on screen is checked in chevron_direction_test.dart.
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: DestinationTile(destination: _country('tr', 'Turkey')),
      );
      expect(find.text('from'), findsOneWidget);
      expect(find.textContaining('JOD'), findsOneWidget);
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);
    });

    testWidgets('regions show how many countries they cover', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: Column(
          children: [
            DestinationTile(destination: _region('أوروبا', 42)),
            DestinationTile(destination: _region('الخليج', 6)),
          ],
        ),
      );
      expect(find.text('42 دولة'), findsOneWidget);
      expect(find.text('6 دول'), findsOneWidget);
    });

    testWidgets('countries have no subtitle', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: DestinationTile(destination: _country('tr', 'Turkey')),
      );
      expect(find.textContaining('countr'), findsNothing);
    });

    testWidgets('the popular badge only shows when asked for', (tester) async {
      final popular = _country('ae', 'الإمارات', popular: true);
      await pumpWidgetInApp(
        tester,
        child: Column(
          children: [
            DestinationTile(destination: popular, showPopularBadge: true),
            DestinationTile(destination: popular),
            DestinationTile(
              destination: _country('eg', 'مصر'),
              showPopularBadge: true,
            ),
          ],
        ),
      );
      expect(find.text('الأكثر طلباً'), findsOneWidget);
    });

    testWidgets('no price: no "من"', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const DestinationRow(
          leading: FlagAvatar(code: 'TR'),
          name: 'تركيا',
        ),
      );
      expect(find.text('من'), findsNothing);
    });

    testWidgets('reads as one button with the name and price', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: DestinationTile(
          destination: _region('Europe', 42),
          onTap: () {},
        ),
      );
      expect(
        tester.getSemantics(find.byType(DestinationRow)),
        matchesSemantics(
          label: 'Europe, from 6.00 JOD, 42 countries',
          isButton: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    testWidgets('a name too long for one line wraps; the row grows only '
        'when it needs to', (tester) async {
      useGoldenPhone(tester);
      Destination bosnia({bool popular = false}) => _country(
        'ba',
        'Bosnia and Herzegovina',
        from: 12.5,
        popular: popular,
      );
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              DestinationTile(destination: _country('tr', 'Turkey')),
              // Two lines of name still fit in 64px.
              DestinationTile(destination: bosnia()),
              // Two lines of name and the badge line do not.
              DestinationTile(
                destination: bosnia(popular: true),
                showPopularBadge: true,
              ),
            ],
          ),
        ),
      );
      final names = find.text('Bosnia and Herzegovina');
      for (final name in names.evaluate()) {
        final paragraph = name.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.size.height, greaterThan(30));
      }

      final rows = find.byType(DestinationRow);
      expect(tester.getSize(rows.at(0)).height, DestinationRow.height);
      expect(tester.getSize(rows.at(1)).height, DestinationRow.height);
      expect(
        tester.getSize(rows.at(2)).height,
        greaterThan(DestinationRow.height),
      );
    });

    testWidgets('a long name keeps its full width; the badge moves below it', (
      tester,
    ) async {
      useGoldenPhone(tester);
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: Column(
          children: [
            DestinationTile(
              destination: _country(
                'ae',
                'United Arab Emirates',
                popular: true,
              ),
              showPopularBadge: true,
            ),
            DestinationTile(
              destination: _country('tr', 'Turkey', popular: true),
              showPopularBadge: true,
            ),
          ],
        ),
      );
      final badges = find.text('Popular');
      expect(badges, findsNWidgets(2));

      final uae = find.text('United Arab Emirates');
      final paragraph = tester.renderObject<RenderParagraph>(uae);
      expect(paragraph.didExceedMaxLines, isFalse);
      // Under the name rather than beside it.
      expect(
        tester.getTopLeft(badges.first).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(uae).dy),
      );

      // A short name keeps the badge on its line.
      final turkey = find.text('Turkey');
      expect(
        tester.getCenter(badges.last).dy,
        moreOrLessEquals(tester.getCenter(turkey).dy, epsilon: 2),
      );
      expect(
        tester.getTopLeft(badges.last).dx,
        greaterThan(tester.getTopRight(turkey).dx),
      );
    });

    testWidgets('a subtitle is never cut for the badge: the badge sits '
        'beside it when both fit, otherwise on its own line', (tester) async {
      useGoldenPhone(tester);
      const longSubtitle = 'United Arab Emirates';
      await pumpWidgetInApp(
        tester,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              DestinationRow(
                leading: const FlagAvatar(code: 'AE'),
                name: 'جمهورية البوسنة والهرسك الاتحادية',
                subtitle: longSubtitle,
                popular: true,
                fromPrice: const Money(3.5, 'JOD'),
              ),
              DestinationRow(
                leading: const FlagAvatar(code: 'TR'),
                name: 'جمهورية البوسنة والهرسك الاتحادية',
                subtitle: 'UAE',
                popular: true,
                fromPrice: const Money(3.5, 'JOD'),
              ),
            ],
          ),
        ),
      );
      final badges = find.text('الأكثر طلباً');
      expect(badges, findsNWidgets(2));
      // The name has no room for the badge on its line.
      final names = find.text('جمهورية البوسنة والهرسك الاتحادية');
      expect(
        tester.getTopLeft(badges.first).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(names.first).dy),
      );

      final long = find.text(longSubtitle);
      expect(
        tester.renderObject<RenderParagraph>(long).didExceedMaxLines,
        isFalse,
      );
      // Under the subtitle.
      expect(
        tester.getTopLeft(badges.first).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(long).dy),
      );

      // A short subtitle keeps the badge beside it.
      final short = find.text('UAE');
      expect(
        tester.getCenter(badges.last).dy,
        moreOrLessEquals(tester.getCenter(short).dy, epsilon: 2),
      );
    });

    for (final locale in goldenLocales) {
      final ar = locale.languageCode == 'ar';
      testWidgets('popular badge placement, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 420) * goldenPixelRatio;
        final countries = [
          // Fits beside the name.
          _country('tr', ar ? 'تركيا' : 'Turkey', from: 4, popular: true),
          // Too long for the badge too: it moves under the name.
          _country(
            'ae',
            ar ? 'الإمارات العربية المتحدة' : 'United Arab Emirates',
            from: 4,
            popular: true,
          ),
          // Too long for one line even alone: wraps to two, badge below.
          _country(
            'ba',
            ar ? 'البوسنة والهرسك' : 'Bosnia and Herzegovina',
            from: 12.5,
            popular: true,
          ),
        ];
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final d in countries) ...[
                    DestinationTile(
                      destination: d,
                      showPopularBadge: true,
                      onTap: () {},
                    ),
                    const SizedBox(height: 12),
                  ],
                  // With a subtitle, the badge goes beside it.
                  Builder(
                    builder: (context) => DestinationRow(
                      leading: const FlagAvatar(icon: FlagAvatar.regionIcon),
                      name: ar
                          ? 'الشرق الأوسط وشمال أفريقيا'
                          : 'Middle East & Africa',
                      subtitle: ar ? '14 دولة' : '14 countries',
                      fromPrice: const Money(9, 'JOD'),
                      popular: true,
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
            locale: locale,
          ),
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/destination_rows_badge_${locale.languageCode}.png',
          ),
        );
      });

      testWidgets('destination rows, ${locale.languageCode}', (tester) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 540) * goldenPixelRatio;
        final rows = [
          _country('jo', ar ? 'الأردن' : 'Jordan', from: 3),
          _country('tr', ar ? 'تركيا' : 'Turkey', from: 4),
          _country(
            'ae',
            ar ? 'الإمارات' : 'United Arab Emirates',
            from: 4,
            popular: true,
          ),
          _country('eg', ar ? 'مصر' : 'Egypt', from: 4),
          _region(ar ? 'أوروبا' : 'Europe', 35),
          _region(ar ? 'عالمية' : 'Global', 120, global: true),
        ];
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final d in rows) ...[
                    DestinationTile(
                      destination: d,
                      showPopularBadge: true,
                      onTap: () {},
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FlagStack(
                      flags: [
                        (
                          url: 'https://jawroam.com/storage/flags/tr.svg',
                          code: 'TR',
                        ),
                        (
                          url: 'https://jawroam.com/storage/flags/ae.svg',
                          code: 'AE',
                        ),
                        (
                          url: 'https://jawroam.com/storage/flags/eg.svg',
                          code: 'EG',
                        ),
                        (
                          url: 'https://jawroam.com/storage/flags/jo.svg',
                          code: 'JO',
                        ),
                        (
                          url: 'https://jawroam.com/storage/flags/tr.svg',
                          code: 'TR',
                        ),
                      ],
                      total: 34,
                    ),
                  ),
                ],
              ),
            ),
            locale: locale,
          ),
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/destination_rows_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
