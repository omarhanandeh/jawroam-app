// Install steps (T-4.4): the phone's own guide opens, `?platform=` picks
// the other one, the Markdown follows the direction, the video and WhatsApp
// links, the empty state with the WhatsApp card, the error view, and golden
// images in both languages.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/esims/data/tutorials_repository.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// Answers [items], or throws [error]; records the platforms asked for.
class _FakeTutorials implements TutorialsRepository {
  _FakeTutorials({this.error});

  List<Tutorial> items = const [];
  Object? error;
  final List<TutorialPlatform> asked = [];

  @override
  Future<List<Tutorial>> fetch({
    required TutorialPlatform platform,
    TutorialStage stage = TutorialStage.install,
  }) async {
    asked.add(platform);
    final e = error;
    if (e != null) throw e;
    return items;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(
    WidgetTester tester, {
    String location = AppRoutes.installSteps,
    ClientInfo client = testAppClient,
    TutorialsRepository? repository,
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
    expect(fake.asked, [TutorialPlatform.ios]);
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
