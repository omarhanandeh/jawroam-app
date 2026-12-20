// Install steps (T-4.4): the phone's own guide opens, `?platform=` picks
// the other one, the Markdown follows the direction, the video and WhatsApp
// links, the empty state with the WhatsApp card, the error view, the
// Android brand chips (preselected from the manufacturer, remembered for the
// session), `phone_language` from the system locale, guide images (loading,
// error and retry, full screen with zoom), and golden images in both
// languages.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/phone_language.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/pill_chip.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/esims/data/tutorials_repository.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// One `fetch` call.
typedef _Ask = ({TutorialPlatform platform, String? brand, String? language});

/// Answers [items], or throws [error]; records what was asked for. With
/// [mock], answers from the mock fixtures instead (in Arabic).
class _FakeTutorials implements TutorialsRepository {
  _FakeTutorials({this.error, bool mock = false})
    : _mock = mock ? MockTutorialsRepository(MockFixtures()) : null;

  final MockTutorialsRepository? _mock;
  List<Tutorial> items = const [];
  List<DeviceBrand> brands = const [];
  Object? error;
  final List<_Ask> asked = [];

  @override
  Future<TutorialList> fetch({
    required TutorialPlatform platform,
    TutorialStage stage = TutorialStage.install,
    String? brand,
    String? phoneLanguage,
  }) async {
    asked.add((platform: platform, brand: brand, language: phoneLanguage));
    final e = error;
    if (e != null) throw e;
    final mock = _mock;
    if (mock != null) {
      return mock.fetch(
        platform: platform,
        stage: stage,
        brand: brand,
        phoneLanguage: phoneLanguage,
      );
    }
    return TutorialList(items, brands: brands);
  }
}

/// An Android phone made by [manufacturer].
ClientInfo _android(String? manufacturer) => ClientInfo(
  platform: 'android',
  appVersion: '1.0.0',
  manufacturer: manufacturer,
);

/// An image that is already loaded: [image].
class _ReadyImage extends ImageProvider<_ReadyImage> {
  _ReadyImage(this.image);

  final ui.Image image;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_ReadyImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: image.clone())),
      );
}

/// An image that fails to load.
class _BrokenImage extends ImageProvider<_BrokenImage> {
  const _BrokenImage();

  @override
  Future<_BrokenImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_BrokenImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(Future<ImageInfo>.error(StateError('404')));
}

const _samsung = DeviceBrand(slug: 'samsung', name: 'سامسونج');

/// A Samsung guide whose body is one image.
const _imageGuide = Tutorial(
  id: 11,
  slug: 'install-samsung',
  title: 'سامسونج',
  platform: TutorialPlatform.android,
  stage: TutorialStage.install,
  body: '![شاشة إضافة eSIM](https://cdn.test/step1.png)',
  brand: _samsung,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(
    WidgetTester tester, {
    String location = AppRoutes.installSteps,
    ClientInfo client = testAppClient,
    TutorialsRepository? repository,
    ImageProvider Function(String url)? images,
  }) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      client: client,
      config: _config,
      overrides: [
        if (repository != null)
          tutorialsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    if (images != null) tutorialImageProvider = images;
    // Pushed, as the install card and Help open it.
    await app.go(AppRoutes.store);
    unawaited(app.router.push(location));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('opens this phone\'s guide from the mock (Android)', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('خطوات التثبيت'), findsOneWidget);
    expect(find.text('تثبيت الشريحة على Android'), findsOneWidget);
    expect(find.text('التثبيت باستخدام رمز QR من جهاز آخر'), findsOneWidget);
    // The Markdown body: headings, the bullet and the numbered steps.
    expect(find.byType(MarkdownBody), findsNWidgets(2));
    expect(find.text('قبل البدء'), findsOneWidget);
    expect(
      find.textContaining('مدير شرائح SIM', findRichText: true),
      findsOneWidget,
    );
    // Only the first guide has a video.
    expect(find.text('شوف الفيديو'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('محتاج مساعدة؟'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('محتاج مساعدة؟'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(MarkdownBody).first)),
      TextDirection.rtl,
    );
  });

  testWidgets('an iPhone opens the iPhone guide', (tester) async {
    final fake = _FakeTutorials();
    await open(
      tester,
      client: const ClientInfo(platform: 'ios', appVersion: '1.0.0'),
      repository: fake,
    );
    expect(fake.asked.map((a) => a.platform), [TutorialPlatform.ios]);
    // No brand on iOS, and no chips.
    expect(fake.asked.single.brand, isNull);
    expect(find.byType(BrandChips), findsNothing);
  });

  testWidgets('?platform= opens the other phone\'s guide', (tester) async {
    await open(
      tester,
      location: AppRoutes.installStepsLocation(platform: TutorialPlatform.ios),
    );
    expect(find.text('تثبيت الشريحة على iPhone'), findsOneWidget);
    expect(find.text('تثبيت الشريحة على Android'), findsNothing);
    expect(
      AppRoutes.installStepsLocation(platform: TutorialPlatform.android),
      '/install-steps?platform=android',
    );
    expect(AppRoutes.installStepsLocation(), '/install-steps');
  });

  testWidgets('English guides are left to right', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    await open(tester);
    expect(find.text('Install steps'), findsOneWidget);
    expect(find.text('Install your eSIM on Android'), findsOneWidget);
    expect(find.text('Before you start'), findsOneWidget);
    expect(find.text('Watch the video'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(MarkdownBody).first)),
      TextDirection.ltr,
    );
  });

  testWidgets('"Watch the video" opens YouTube outside the app', (
    tester,
  ) async {
    final opened = <Uri>[];
    final app = await open(tester);
    // The same page, with a launcher that records instead of opening.
    unawaited(
      app.router.routerDelegate.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => InstallStepsPage(
            launcher: (uri, mode) async {
              expect(mode, LaunchMode.externalApplication);
              opened.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('شوف الفيديو').last);
    await tester.pump();
    expect(
      opened.single.toString(),
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );

    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تواصل معنا').last);
    await tester.pump();
    expect(opened.last.host, 'wa.me');
    expect(
      opened.last.queryParameters['text'],
      'مرحبا، بدي مساعدة بتثبيت الشريحة',
    );
  });

  testWidgets('no guides: an empty state and the WhatsApp card', (
    tester,
  ) async {
    await open(tester, repository: _FakeTutorials());
    expect(find.text('ما في خطوات تثبيت هلّأ'), findsOneWidget);
    expect(find.byType(WhatsAppSupportCard), findsOneWidget);
    expect(find.text('ابدأ المحادثة'), findsOneWidget);
    expect(find.byType(MarkdownBody), findsNothing);
  });

  testWidgets('an error shows the error view, and retry loads', (tester) async {
    final fake = _FakeTutorials(
      error: const ApiException(
        statusCode: 503,
        errorCode: 'maintenance',
        message: 'صيانة',
      ),
    );
    await open(tester, repository: fake);
    expect(find.byType(ErrorView), findsOneWidget);

    fake
      ..error = null
      ..items = [
        const Tutorial(
          id: 1,
          slug: 's',
          title: 'دليل',
          platform: TutorialPlatform.android,
          stage: TutorialStage.install,
          body: 'نص',
        ),
      ];
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('دليل'), findsOneWidget);
    expect(find.text('شوف الفيديو'), findsNothing);
  });

  group('brand chips', () {
    Finder chip(String slug) => find.byKey(ValueKey('brand-$slug'));
    bool selected(WidgetTester tester, String slug) =>
        tester.widget<PillChip>(chip(slug)).selected;

    testWidgets('Android lists the brands, then "my brand isn\'t listed"', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android(null), repository: fake);
      expect(find.text('شو نوع جهازك؟'), findsOneWidget);
      final labels = tester
          .widgetList<PillChip>(find.byType(PillChip))
          .map((c) => c.label);
      expect(labels, ['سامسونج', 'شاومي', 'هونر', 'جهازي مش موجود']);
      // No manufacturer: no brand, and one request.
      expect(selected(tester, 'none'), isTrue);
      expect(fake.asked.single.brand, isNull);
      expect(find.text('تثبيت الشريحة على Android'), findsOneWidget);
    });

    testWidgets('the phone\'s manufacturer preselects its brand', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android('samsung'), repository: fake);
      // One request, with the manufacturer's slug.
      expect(fake.asked.map((a) => a.brand), ['samsung']);
      expect(selected(tester, 'samsung'), isTrue);
      expect(selected(tester, 'none'), isFalse);
      expect(find.text('تثبيت الشريحة على سامسونج'), findsOneWidget);
      // The brand guide comes first.
      final cards = tester.widgetList<TutorialCard>(find.byType(TutorialCard));
      expect(cards.first.tutorial.slug, 'install-samsung');
    });

    testWidgets('the manufacturer matches in any case ("HONOR")', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android('HONOR'), repository: fake);
      expect(fake.asked.last.brand, 'honor');
      expect(selected(tester, 'honor'), isTrue);
      expect(find.text('تثبيت الشريحة على هونر'), findsOneWidget);
    });

    testWidgets('an alias maps the manufacturer to its brand ("Redmi")', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android('Redmi'), repository: fake);
      expect(fake.asked.last.brand, 'xiaomi');
      expect(selected(tester, 'xiaomi'), isTrue);
    });

    testWidgets('an unlisted manufacturer selects "not listed"', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android('Google'), repository: fake);
      // Sent as it is: the server answers an unknown slug as no brand.
      expect(fake.asked.map((a) => a.brand), ['google']);
      expect(selected(tester, 'none'), isTrue);
      expect(find.text('تثبيت الشريحة على Android'), findsOneWidget);
    });

    testWidgets('a manufacturer that can\'t be a slug sends no brand', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android('Some Maker'), repository: fake);
      expect(fake.asked.map((a) => a.brand), [null]);
      expect(selected(tester, 'none'), isTrue);
    });

    testWidgets('a tapped chip loads its guides and is kept for the session', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      final app = await open(
        tester,
        client: _android('samsung'),
        repository: fake,
      );
      await tester.tap(chip('xiaomi'));
      await tester.pumpAndSettle();
      expect(fake.asked.last.brand, 'xiaomi');
      expect(selected(tester, 'xiaomi'), isTrue);
      expect(find.text('تثبيت الشريحة على شاومي'), findsOneWidget);

      await tester.tap(chip('none'));
      await tester.pumpAndSettle();
      expect(fake.asked.last.brand, isNull);
      expect(selected(tester, 'none'), isTrue);
      expect(find.text('تثبيت الشريحة على Android'), findsOneWidget);
      expect(find.text('تثبيت الشريحة على سامسونج'), findsNothing);

      // Back and open again: still no brand, not the phone's own.
      app.router.pop();
      await tester.pumpAndSettle();
      fake.asked.clear();
      unawaited(app.router.push(AppRoutes.installSteps));
      await tester.pumpAndSettle();
      expect(fake.asked.map((a) => a.brand), [null]);
      expect(selected(tester, 'none'), isTrue);
    });

    testWidgets('reopening asks for the phone\'s brand again, once', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      final app = await open(
        tester,
        client: _android('samsung'),
        repository: fake,
      );
      app.router.pop();
      await tester.pumpAndSettle();
      fake.asked.clear();
      unawaited(app.router.push(AppRoutes.installSteps));
      await tester.pumpAndSettle();
      expect(fake.asked.map((a) => a.brand), ['samsung']);
      expect(selected(tester, 'samsung'), isTrue);
    });

    testWidgets('a failed brand switch shows the error under the chips', (
      tester,
    ) async {
      final fake = _FakeTutorials(mock: true);
      await open(tester, client: _android(null), repository: fake);
      fake.error = const ApiException(
        statusCode: 503,
        errorCode: 'maintenance',
        message: 'صيانة',
      );
      await tester.tap(chip('samsung'));
      await tester.pumpAndSettle();
      expect(find.byType(BrandChips), findsOneWidget);
      expect(selected(tester, 'samsung'), isTrue);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byType(TutorialCard), findsNothing);

      fake.error = null;
      await tester.tap(
        find.descendant(
          of: find.byType(ErrorView),
          matching: find.byType(AppButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('تثبيت الشريحة على سامسونج'), findsOneWidget);
    });

    testWidgets('chips follow the direction (RTL in Arabic, LTR in English)', (
      tester,
    ) async {
      await open(tester, client: _android(null));
      final first = tester.getRect(chip('samsung'));
      final second = tester.getRect(chip('xiaomi'));
      expect(
        Directionality.of(tester.element(find.byType(BrandChips))),
        TextDirection.rtl,
      );
      // The first chip is on the right in Arabic.
      expect(first.left, greaterThan(second.right));
      expect(first.right, closeTo(390 - 16, 1));
    });
  });

  group('phone_language', () {
    test('Arabic system language is ar, anything else en', () {
      expect(phoneLanguageOf(const [Locale('ar', 'JO')]), 'ar');
      expect(phoneLanguageOf(const [Locale('en', 'US'), Locale('ar')]), 'en');
      expect(phoneLanguageOf(const [Locale('fr')]), 'en');
      expect(phoneLanguageOf(const []), 'en');
    });

    testWidgets('follows the system locale, not the app language', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('ar', 'JO')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      final fake = _FakeTutorials(mock: true);
      await open(tester, repository: fake);
      expect(find.text('Install steps'), findsOneWidget);
      expect(fake.asked.map((a) => a.language).toSet(), {'ar'});
    });

    testWidgets('an English phone with the app in Arabic sends en', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final fake = _FakeTutorials();
      await open(
        tester,
        client: const ClientInfo(platform: 'ios', appVersion: '1.0.0'),
        repository: fake,
      );
      expect(find.text('خطوات التثبيت'), findsOneWidget);
      expect(fake.asked.single.language, 'en');
    });
  });

  group('images', () {
    late ui.Image picture;

    setUp(() async {
      picture = (await TestWidgetsFlutterBinding.instance.runAsync(
        () => createTestImage(width: 300, height: 600),
      ))!;
    });

    _FakeTutorials imageGuide() => _FakeTutorials()
      ..items = const [_imageGuide]
      ..brands = const [_samsung];

    testWidgets('a loading image is a placeholder as wide as the card', (
      tester,
    ) async {
      await open(tester, client: _android('samsung'), repository: imageGuide());
      final box = find.byType(AspectRatio);
      expect(box, findsOneWidget);
      final card = tester.getRect(find.byType(MarkdownBody));
      expect(tester.getSize(box).width, closeTo(card.width, 0.5));
      expect(find.byIcon(Symbols.image), findsOneWidget);
      // It doesn't open while loading.
      await tester.tap(box);
      await tester.pumpAndSettle();
      expect(find.byType(TutorialImageViewer), findsNothing);
    });

    testWidgets('a loaded image fits the width and opens full screen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        client: _android('samsung'),
        repository: imageGuide(),
        images: (_) => _ReadyImage(picture),
      );
      final image = find.descendant(
        of: find.byType(TutorialImage),
        matching: find.byType(RawImage),
      );
      final card = tester.getRect(find.byType(MarkdownBody));
      final size = tester.getSize(image);
      expect(size.width, closeTo(card.width, 0.5));
      // Its own aspect ratio (1:2).
      expect(size.height, closeTo(size.width * 2, 1));
      expect(
        tester.getSemantics(find.bySemanticsLabel('شاشة إضافة eSIM')),
        matchesSemantics(
          label: 'شاشة إضافة eSIM',
          hint: 'اضغط عشان تكبّر الصورة',
          isImage: true,
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();

      await tester.tap(image);
      await tester.pumpAndSettle();
      expect(find.byType(TutorialImageViewer), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);

      // Double-tap zooms in, again zooms out.
      double scale() => tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!
          .value
          .getMaxScaleOnAxis();
      Future<void> doubleTap() async {
        final center = tester.getCenter(find.byType(InteractiveViewer));
        await tester.tapAt(center);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(center);
        await tester.pumpAndSettle();
      }

      await doubleTap();
      expect(scale(), greaterThan(1));
      await doubleTap();
      expect(scale(), 1);

      await tester.tap(find.byTooltip('سكّر'));
      await tester.pumpAndSettle();
      expect(find.byType(TutorialImageViewer), findsNothing);
      expect(find.byType(InstallStepsPage), findsOneWidget);
    });

    testWidgets('a failed image says so, and a tap loads it again', (
      tester,
    ) async {
      var fail = true;
      await open(
        tester,
        client: _android('samsung'),
        repository: imageGuide(),
        images: (_) => fail ? const _BrokenImage() : _ReadyImage(picture),
      );
      expect(find.text('ما قدرنا نحمّل الصورة'), findsOneWidget);
      expect(find.text('اضغط وجرّب كمان مرة'), findsOneWidget);
      expect(find.byIcon(Symbols.broken_image), findsOneWidget);

      fail = false;
      await tester.tap(find.text('ما قدرنا نحمّل الصورة'));
      await tester.pumpAndSettle();
      expect(find.text('ما قدرنا نحمّل الصورة'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(TutorialImage),
          matching: find.byType(RawImage),
        ),
        findsOneWidget,
      );
      // Tapping the error box never opened the viewer.
      expect(find.byType(TutorialImageViewer), findsNothing);
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('install steps, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        await open(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(InstallStepsPage),
          matchesGoldenFile(goldenFile('install_steps', locale)),
        );
      });

      testWidgets('install steps brand, ${locale.languageCode}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        await open(tester, client: _android('samsung'));
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(InstallStepsPage),
          matchesGoldenFile(goldenFile('install_steps_brand', locale)),
        );
      });

      testWidgets('install steps empty, ${locale.languageCode}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        await open(tester, repository: _FakeTutorials());
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(InstallStepsPage),
          matchesGoldenFile(goldenFile('install_steps_empty', locale)),
        );
      });
    }
  });
}
