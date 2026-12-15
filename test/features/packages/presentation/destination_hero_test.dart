import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/glass_chip.dart';
import 'package:jawroam_app/core/widgets/hero_strip.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/packages/domain/package.dart';
import 'package:jawroam_app/features/packages/presentation/widgets/destination_hero.dart';

import '../../../helpers/widget_test_app.dart';
import '../../../mock_api/fixture_files.dart';

DestinationDetails _fixture(String name) => DestinationDetails.fromJson(
  (readFixture(name) as Map<String, dynamic>)['data'] as Map<String, dynamic>,
);

Package _package(
  List<String> operators, {
  String? speed,
  ValidityStarts? starts,
}) => Package(
  offerId: operators.join(),
  packageId: 1,
  type: PackageType.data,
  name: 'p',
  days: 7,
  dataGb: 1,
  dataMb: 1024,
  dailyCap: null,
  price: const Money(1, 'JOD'),
  originalPrice: null,
  bestValue: false,
  popular: false,
  speed: speed,
  operators: operators,
  topupSupported: false,
  validityStarts: starts,
  coveredCountriesCount: 1,
);

void main() {
  setUp(() {
    // No network in tests: the photo and the flag fail, which leaves the
    // gradient and the emoji flag.
    heroImageProvider = (_) => MemoryImage(Uint8List(0));
    flagSvgLoader = (_) => const SvgStringLoader('<not svg');
  });
  tearDown(() {
    heroImageProvider = CachedNetworkImageProvider.new;
    flagSvgLoader = SvgNetworkLoader.new;
  });

  group('heroOperators and heroSpeeds', () {
    test('each operator and speed once, in order, case ignored', () {
      final packages = [
        _package(['Turkcell', 'Vodafone'], speed: '4G/5G'),
        _package([' vodafone ', 'Türk Telekom', ''], speed: '4g/5g'),
        _package(['TURKCELL'], speed: 'LTE'),
        _package([]),
      ];
      expect(heroOperators(packages), ['Turkcell', 'Vodafone', 'Türk Telekom']);
      expect(heroSpeeds(packages), ['4G/5G', 'LTE']);
    });

    test(
      'heroStartsOnFirstUse only when every package starts on first use',
      () {
        const first = ValidityStarts.onFirstUse;
        expect(
          heroStartsOnFirstUse([
            _package([], starts: first),
            _package([], starts: first),
          ]),
          isTrue,
        );
        expect(
          heroStartsOnFirstUse([
            _package([], starts: first),
            _package([], starts: ValidityStarts.onInstall),
          ]),
          isFalse,
        );
        expect(
          heroStartsOnFirstUse([_package([], starts: first), _package([])]),
          isFalse,
        );
        expect(heroStartsOnFirstUse(const []), isFalse);
      },
    );
  });

  group('DestinationHero', () {
    testWidgets('a country: flag, names, operators and speed', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: DestinationHero(details: _fixture('destination_country.json')),
      );
      final hero = tester.widget<HeroStrip>(find.byType(HeroStrip));
      expect(hero.name, 'تركيا');
      expect(hero.nameAlt, 'Turkey');
      expect(hero.flagCode, 'TR');
      expect(hero.flagUrl, endsWith('tr.svg'));
      expect(hero.icon, isNull);
      expect(hero.countriesCount, isNull);
      expect(hero.operators, ['Turkcell', 'Vodafone']);
      // Every Turkey package has validity_starts = on_first_use.
      expect(find.text('تبدأ عند أول استخدام'), findsOneWidget);
      expect(find.text('4G/5G'), findsOneWidget);
    });

    testWidgets('a region: icon and country count, no operators', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: DestinationHero(details: _fixture('destination_region.json')),
      );
      final hero = tester.widget<HeroStrip>(find.byType(HeroStrip));
      expect(hero.icon, FlagAvatar.regionIcon);
      expect(hero.flagUrl, isNull);
      expect(hero.operators, isEmpty);
      expect(hero.countriesCount, 42);
      expect(find.text('42 countries on one eSIM'), findsOneWidget);
      // Europe's packages are on_install (and one unknown): no "starts on
      // first use" chip, only the speed. A package without `speed` adds
      // no chip.
      expect(find.text('Starts on first use'), findsNothing);
      expect(find.byType(GlassChip), findsOneWidget);
      expect(find.text('4G/5G'), findsOneWidget);
    });
  });
}
