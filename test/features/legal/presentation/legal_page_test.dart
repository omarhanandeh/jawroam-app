import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/legal/presentation/legal_page.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_web_engine.dart';
import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  legal: LegalInfo(
    termsUrl: 'https://jawroam.com/ar/terms',
    privacyUrl: 'https://jawroam.com/ar/privacy',
  ),
);

bool _isFullscreenDialog(WidgetTester tester) {
  final route = ModalRoute.of(tester.element(find.byType(LegalPage)));
  return route is PageRoute && route.fullscreenDialog;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('LegalDoc', () {
    test('parses the two route segments only', () {
      expect(LegalDoc.tryParse('terms'), LegalDoc.terms);
      expect(LegalDoc.tryParse('privacy'), LegalDoc.privacy);
      expect(LegalDoc.tryParse('cookies'), isNull);
      expect(LegalDoc.tryParse(null), isNull);
    });
  });

  testWidgets('login\'s Terms link opens 10.4 as a full-screen dialog', (
    tester,
  ) async {
    useGoldenPhone(tester);
    final app = await pumpTestApp(tester, config: _config);
    await app.go('/auth/login');
    // "الشروط" is a link span inside the line under the card.
    final terms = find.textRange.ofSubstring('الشروط');
    await tester.ensureVisible(find.textContaining('الشروط').last);
    await tester.tapOnText(terms.first);
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsOneWidget);
    expect(_isFullscreenDialog(tester), isTrue);
    expect(find.text('الشروط والأحكام'), findsOneWidget);
    expect(FakeWebEngine.last.loads, [
      Uri.parse('https://jawroam.com/ar/terms'),
    ]);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('10.4a opens the privacy URL with its title', (tester) async {
    final app = await pumpTestApp(tester, config: _config);
    app.router.push('/legal/privacy');
    await tester.pumpAndSettle();
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
    expect(_isFullscreenDialog(tester), isTrue);
    expect(FakeWebEngine.last.loads, [
      Uri.parse('https://jawroam.com/ar/privacy'),
    ]);
  });

  testWidgets('10.4b: a failed load shows the error, and retry reloads', (
    tester,
  ) async {
    final app = await pumpTestApp(tester, config: _config);
    app.router.push('/legal/terms');
    await tester.pumpAndSettle();
    final engine = FakeWebEngine.last;
    engine.callbacks.onError();
    await tester.pumpAndSettle();
    expect(find.text('ما قدرنا نفتح الصفحة'), findsOneWidget);
    expect(find.text('الشروط والأحكام'), findsOneWidget);

    await tester.tap(find.text('جرّب مرة ثانية'));
    await tester.pumpAndSettle();
    expect(find.text('ما قدرنا نفتح الصفحة'), findsNothing);
    expect(engine.loads, hasLength(2));
  });

  testWidgets('follows the language: the page loads the new URL', (
    tester,
  ) async {
    // The mock answers app-config in the app's language, as the server.
    var lang = 'ar';
    final app = await pumpTestApp(
      tester,
      configRepository: MockAppConfigRepository(
        MockFixtures(languageCode: () => lang),
      ),
    );
    app.router.push('/legal/privacy');
    await tester.pumpAndSettle();
    final engine = FakeWebEngine.last;
    expect(engine.loads, [Uri.parse('https://jawroam.com/ar/privacy')]);

    lang = 'en';
    await app.container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(FakeWebEngine.all, [engine], reason: 'the same page');
    expect(engine.loads.last, Uri.parse('https://jawroam.com/en/privacy'));
  });

  testWidgets('without a URL it shows an error and loads nothing', (
    tester,
  ) async {
    final app = await pumpTestApp(
      tester,
      config: const RemoteAppConfig(
        legal: LegalInfo(termsUrl: 'javascript:alert(1)'),
      ),
    );
    app.router.push('/legal/terms');
    await tester.pumpAndSettle();
    expect(find.byType(AppWebViewPage), findsNothing);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('الشروط والأحكام'), findsOneWidget);
    expect(FakeWebEngine.all, isEmpty);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalPage), findsNothing);
  });

  testWidgets('English: the title and the bar are left to right', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({LocaleNotifier.key: 'en'});
    final app = await pumpTestApp(tester, config: _config);
    app.router.push('/legal/terms');
    await tester.pumpAndSettle();
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(LegalPage))),
      TextDirection.ltr,
    );
  });
}
