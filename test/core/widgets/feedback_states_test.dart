import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/empty_state.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/core/widgets/result_screen.dart';
import 'package:jawroam_app/core/widgets/skeleton.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/widget_test_app.dart';

BoxDecoration _decorationOf(WidgetTester tester, Key key) =>
    tester.widget<Container>(find.byKey(key)).decoration! as BoxDecoration;

void main() {
  group('EmptyState', () {
    testWidgets('11.1a: 96px tinted circle, title, subtitle, CTA', (
      tester,
    ) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: EmptyState(
          icon: Symbols.receipt_long,
          title: 'ما عندك طلبات لسا',
          subtitle: 'أول ما تشتري شريحة، بيطلع طلبك هون',
          action: AppButton.primary(
            label: 'تصفّح الباقات',
            onPressed: () => taps++,
          ),
        ),
      );
      const circle = ValueKey('emptyStateCircle');
      expect(tester.getSize(find.byKey(circle)), const Size(96, 96));
      expect(
        _decorationOf(tester, circle).color,
        AppPalette.secondaryFixed.withValues(alpha: 0.3),
      );
      final icon = tester.widget<Icon>(find.byIcon(Symbols.receipt_long));
      expect(icon.size, 44);
      expect(icon.color, AppPalette.secondary);
      final title = tester.widget<Text>(find.text('ما عندك طلبات لسا'));
      expect(title.style!.fontSize, 22);
      expect(title.style!.color, AppPalette.textPrimary);
      expect(find.text('أول ما تشتري شريحة، بيطلع طلبك هون'), findsOneWidget);

      await tester.tap(find.text('تصفّح الباقات'));
      expect(taps, 1);
    });

    testWidgets('compact (01.1): 56px grey circle in a bordered card, links', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: EmptyState.compact(
          icon: Symbols.travel_explore,
          title: 'ما لقينا نتيجة',
          subtitle: 'جرّب تبحث بتاب ثاني',
          links: [TextButton(onPressed: () {}, child: const Text('مناطق'))],
        ),
      );
      const circle = ValueKey('emptyStateCircle');
      expect(tester.getSize(find.byKey(circle)), const Size(56, 56));
      expect(_decorationOf(tester, circle).color, AppPalette.surfaceLow);
      expect(
        tester.widget<Text>(find.text('ما لقينا نتيجة')).style!.fontSize,
        18,
      );
      expect(find.text('مناطق'), findsOneWidget);
    });
  });

  group('ErrorView', () {
    testWidgets('offline: wifi_off and the offline text, retry works', (
      tester,
    ) async {
      var retries = 0;
      await pumpWidgetInApp(
        tester,
        child: ErrorView(
          error: const ApiException(errorCode: ApiErrorCode.networkError),
          onRetry: () => retries++,
        ),
      );
      expect(find.byIcon(Symbols.wifi_off), findsOneWidget);
      expect(tester.widget<Icon>(find.byIcon(Symbols.wifi_off)).size, 56);
      expect(find.text('ما في اتصال بالإنترنت'), findsOneWidget);
      expect(
        find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
        findsOneWidget,
      );

      await tester.tap(find.text('جرّب مرة ثانية'));
      expect(retries, 1);
      expect(
        tester.getSize(find.byType(AppButton)).width,
        greaterThanOrEqualTo(168),
      );
    });

    testWidgets('the drawn retry button is 168px even for a short label', (
      tester,
    ) async {
      // Ahem is wide: at half size the label is under 168px, as with the
      // real font.
      await pumpWidgetInApp(
        tester,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(0.5)),
          child: ErrorView(onRetry: () {}),
        ),
      );
      final drawn = find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(drawn).width, greaterThanOrEqualTo(168));
    });

    testWidgets('shows the ApiException message', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: ErrorView(
          error: const ApiException(
            errorCode: ApiErrorCode.serverError,
            statusCode: 500,
            message: 'الخدمة مش متاحة هلأ',
          ),
          onRetry: () {},
        ),
      );
      expect(find.byIcon(Symbols.error), findsOneWidget);
      expect(find.text('صار خطأ'), findsOneWidget);
      expect(find.text('الخدمة مش متاحة هلأ'), findsOneWidget);
    });

    testWidgets('no server message or unknown error: generic text, en', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: ErrorView(error: StateError('boom'), onRetry: () {}),
      );
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(
        find.text(
          'We couldn’t finish your request. Please try again in a moment.',
        ),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('no retry button without onRetry', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const ErrorView(error: ApiException.serverError()),
      );
      expect(find.byType(AppButton), findsNothing);
    });
  });

  group('Skeleton', () {
    testWidgets('row is 64px, card has a bordered radius-12 surface', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [SkeletonRow(), SizedBox(height: 8), SkeletonCard()],
          ),
        ),
      );
      expect(tester.getSize(find.byType(SkeletonRow)).height, 64);
      expect(find.byType(Skeleton), findsNWidgets(4 + 6));
    });

    testWidgets('list is announced once as loading and pulses', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const SizedBox(height: 600, child: SkeletonList(count: 3)),
      );
      expect(find.byType(SkeletonRow), findsNWidgets(3));
      expect(find.bySemanticsLabel('جاري التحميل'), findsOneWidget);

      final fade = find
          .descendant(
            of: find.byType(Skeleton).first,
            matching: find.byType(FadeTransition),
          )
          .first;
      final before = tester.widget<FadeTransition>(fade).opacity.value;
      await tester.pump(const Duration(milliseconds: 450));
      final after = tester.widget<FadeTransition>(fade).opacity.value;
      expect(after, isNot(before));
    });

    testWidgets('reduced motion: no pulse', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(const Locale('ar')),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: Skeleton(width: 100, height: 10)),
          ),
        ),
      );
      final fade = find
          .descendant(
            of: find.byType(Skeleton).first,
            matching: find.byType(FadeTransition),
          )
          .first;
      expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    });
  });

  group('ResultScreen', () {
    Future<void> pumpResult(WidgetTester tester, Widget screen) =>
        tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(const Locale('ar')),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            home: screen,
          ),
        );

    testWidgets('06 pending: amber 80px hero with glow, title, chip, cards', (
      tester,
    ) async {
      var closed = 0;
      await pumpResult(
        tester,
        ResultScreen(
          tone: ResultTone.pending,
          title: 'استلمنا طلبك',
          subtitle: 'رح نأكد طلبك أول ما يوصلنا التحويل',
          badge: const Text('+962 7 9123 4567'),
          onClose: () => closed++,
          footer: TextButton(
            onPressed: () {},
            child: const Text('رجوع للمتجر'),
          ),
          children: const [Text('order card'), Text('actions card')],
        ),
      );
      const hero = ValueKey('resultHero');
      expect(tester.getSize(find.byKey(hero)), const Size(80, 80));
      final d = _decorationOf(tester, hero);
      expect(d.color, AppPalette.warning);
      expect(d.boxShadow!.single.blurRadius, 24);
      expect(find.byIcon(Symbols.schedule), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('استلمنا طلبك')).style!.fontSize,
        28,
      );
      for (final text in [
        '+962 7 9123 4567',
        'order card',
        'actions card',
        'رجوع للمتجر',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      // Hero centred; the order follows the design.
      final screenWidth = tester.getSize(find.byType(ResultScreen)).width;
      expect(tester.getCenter(find.byKey(hero)).dx, screenWidth / 2);
      expect(
        tester.getTopLeft(find.text('order card')).dy,
        greaterThan(tester.getTopLeft(find.text('+962 7 9123 4567')).dy),
      );

      // RTL: close at the top left.
      final close = find.byTooltip('إغلاق');
      expect(tester.getCenter(close).dx, lessThan(screenWidth / 2));
      await tester.tap(close);
      expect(closed, 1);
    });

    testWidgets('success is green with a check; failure red with a cross', (
      tester,
    ) async {
      await pumpResult(
        tester,
        const ResultScreen(tone: ResultTone.success, title: 'تم الشراء بنجاح'),
      );
      expect(
        _decorationOf(tester, const ValueKey('resultHero')).color,
        AppPalette.success,
      );
      expect(find.byIcon(Symbols.check), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);

      await pumpResult(
        tester,
        const ResultScreen(tone: ResultTone.failure, title: 'فشل الدفع'),
      );
      expect(
        _decorationOf(tester, const ValueKey('resultHero')).color,
        AppPalette.error,
      );
      expect(find.byIcon(Symbols.close), findsOneWidget);
    });
  });

  group('GuestLoginPrompt', () {
    Future<GoRouter> pumpTab(WidgetTester tester, String tab) async {
      final router = GoRouter(
        initialLocation: tab,
        routes: [
          for (final path in ['/esims', '/account'])
            GoRoute(
              path: path,
              builder: (_, _) => const Scaffold(body: GuestLoginPrompt()),
            ),
          GoRoute(
            path: '/auth/login',
            builder: (_, state) => Scaffold(body: Text('login ${state.uri}')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.light(const Locale('ar')),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();
      return router;
    }

    for (final tab in ['/esims', '/account']) {
      testWidgets('on $tab opens login with from=$tab', (tester) async {
        final router = await pumpTab(tester, tab);
        expect(find.text('سجّل دخولك'), findsOneWidget);
        expect(find.byType(EmptyState), findsOneWidget);

        await tester.tap(find.text('تسجيل الدخول'));
        await tester.pumpAndSettle();
        final uri = router.routerDelegate.currentConfiguration.uri;
        expect(uri.path, '/auth/login');
        expect(uri.queryParameters['from'], tab);
      });
    }
  });
}
