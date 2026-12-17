// Help (11.6): the FAQ in both languages, search in the current language
// (folding Arabic variants), the accordions, the install-guide tiles and
// legal links, open to guests, and golden images matching Stitch 11.6.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';
import 'package:jawroam_app/features/esims/presentation/install_steps_page.dart';
import 'package:jawroam_app/features/help/domain/faq_content.dart';
import 'package:jawroam_app/features/help/presentation/help_page.dart';
import 'package:jawroam_app/features/legal/presentation/legal_page.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:jawroam_app/l10n/app_localizations_ar.dart';
import 'package:jawroam_app/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

void main() {
  final AppLocalizations ar = AppLocalizationsAr();
  final AppLocalizations en = AppLocalizationsEn();

  group('faqContent', () {
    test('4 groups with the same questions in both languages', () {
      final arGroups = faqContent(ar);
      final enGroups = faqContent(en);
      expect(arGroups, hasLength(4));
      List<String> ids(List<FaqGroup> g) => [
        for (final group in g) ...group.items.map((i) => i.id),
      ];
      expect(ids(arGroups), ids(enGroups));
      expect(ids(arGroups).toSet(), hasLength(ids(arGroups).length));
      for (final group in [...arGroups, ...enGroups]) {
        expect(group.title, isNotEmpty);
        expect(group.items, isNotEmpty);
        for (final item in group.items) {
          expect(item.question, isNotEmpty);
          expect(item.answer, isNotEmpty);
        }
      }
    });

    test('Arabic text is informal (no يرجى / يمكنك)', () {
      for (final group in faqContent(ar)) {
        for (final item in group.items) {
          expect(item.answer, isNot(contains('يرجى')), reason: item.id);
          expect(item.answer, isNot(contains('يمكنك')), reason: item.id);
        }
      }
    });
  });

  group('filterFaq', () {
    test('an empty query keeps everything', () {
      final groups = faqContent(ar);
      expect(filterFaq(groups, '  '), same(groups));
    });

    test('matches questions and answers, and drops empty groups', () {
      final result = filterFaq(faqContent(en), 'cliq');
      expect(result.map((g) => g.title), ['Payment and refunds']);
      expect(result.single.items.map((i) => i.id), ['payment_methods', 'cliq']);
      expect(
        filterFaq(faqContent(en), 'EID').single.items.single.id,
        'device_support',
      );
    });

    test('ignores Arabic diacritics and alef variants', () {
      // "أثبّت" in the question, typed without hamza or shadda.
      final ids = [
        for (final g in filterFaq(faqContent(ar), 'اثبت'))
          ...g.items.map((i) => i.id),
      ];
      expect(ids, contains('when_install'));
    });

    test('nothing matches', () {
      expect(filterFaq(faqContent(ar), 'zzzz'), isEmpty);
    });
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(WidgetTester tester) async {
    final app = await pumpTestApp(tester, config: _config);
    await app.go('/account/help');
    expect(find.byType(HelpPage), findsOneWidget);
    return app;
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(EditableText), query);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('a guest sees the card, guides and FAQ, first answer open', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('تواصل معنا على واتساب'), findsOneWidget);
    expect(find.text('أدلة التثبيت'), findsOneWidget);
    expect(find.text('تثبيت على iPhone'), findsOneWidget);
    expect(find.text('تثبيت على Android'), findsOneWidget);
    expect(find.text('قبل الشراء'), findsOneWidget);
    expect(find.text(ar.faqWhatIsEsimA), findsOneWidget);
    expect(find.text(ar.faqCallsA), findsNothing);
  });

  testWidgets('tapping a question opens and closes its answer', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text(ar.faqCallsQ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ar.faqCallsQ));
    await tester.pumpAndSettle();
    expect(find.text(ar.faqCallsA), findsOneWidget);
    await tester.tap(find.text(ar.faqCallsQ));
    await tester.pumpAndSettle();
    expect(find.text(ar.faqCallsA), findsNothing);
  });

  testWidgets('search filters in Arabic and shows an empty state', (
    tester,
  ) async {
    await open(tester);
    await search(tester, 'كليك');
    expect(find.byType(FaqTile), findsNothing);
    expect(find.text('ما لقينا سؤال زي هيك'), findsOneWidget);

    await search(tester, 'تجوال');
    final questions = tester
        .widgetList<FaqTile>(find.byType(FaqTile))
        .map((t) => t.item.id);
    expect(questions, ['no_internet', 'roaming']);
    expect(find.text('التثبيت والتفعيل'), findsOneWidget);
    expect(find.text('قبل الشراء'), findsNothing);
  });

  testWidgets('search uses the current language', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    await open(tester);
    await search(tester, 'refund');
    final questions = tester
        .widgetList<FaqTile>(find.byType(FaqTile))
        .map((t) => t.item.id);
    expect(questions, ['refund']);
  });

  testWidgets('the guide tiles open the install steps for each phone', (
    tester,
  ) async {
    final app = await open(tester);
    await tester.tap(find.text('تثبيت على Android'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<InstallStepsPage>(find.byType(InstallStepsPage)).platform,
      TutorialPlatform.android,
    );
    await app.go('/account/help');
    await tester.tap(find.text('تثبيت على iPhone'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<InstallStepsPage>(find.byType(InstallStepsPage)).platform,
      TutorialPlatform.ios,
    );
  });

  testWidgets('the legal links open Terms and Privacy', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('سياسة الخصوصية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سياسة الخصوصية'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<LegalPage>(find.byType(LegalPage)).doc,
      LegalDoc.privacy,
    );
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('help, ${locale.languageCode}', (tester) async {
        SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
        useGoldenPhone(tester);
        await open(tester);
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile('11.6_help', locale)),
        );
      });
    }
  });
}
