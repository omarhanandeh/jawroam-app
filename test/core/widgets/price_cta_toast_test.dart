import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/money.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/app_toast.dart';
import 'package:jawroam_app/core/widgets/price_text.dart';
import 'package:jawroam_app/core/widgets/sticky_cta_bar.dart';

import '../../helpers/widget_test_app.dart';

void main() {
  const price = Money(6.5, 'JOD');

  group('PriceText', () {
    testWidgets('Arabic: Western digits, number isolated, reads RTL', (
      tester,
    ) async {
      await pumpWidgetInApp(tester, child: const PriceText(price));
      final text = tester.widget<Text>(find.byType(Text));
      expect(text.data, '${ltrIsolate('6.50')} د.أ');
      // Follows the paragraph (RTL), as in Stitch: number on the right.
      expect(text.textDirection, isNull);
    });

    testWidgets('English and a discount', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: const PriceText(Money(1.3, 'JOD'), negative: true),
      );
      expect(find.text('${ltrIsolate('-1.30')} JOD'), findsOneWidget);
    });

    testWidgets('a missing price shows a dash', (tester) async {
      await pumpWidgetInApp(tester, child: const PriceText(null));
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('strikethrough is muted and struck out', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const PriceText(price, strikethrough: true),
      );
      final style = tester.widget<Text>(find.byType(Text)).style!;
      expect(style.decoration, TextDecoration.lineThrough);
      expect(style.color, AppPalette.textMuted);
    });
  });

  group('StickyCtaBar', () {
    testWidgets('total on the start side, CTA on the end side (RTL)', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        bottomBar: StickyCtaBar(
          total: price,
          cta: AppButton.primary(label: 'ادفع الآن', onPressed: () {}),
        ),
      );
      expect(find.text('الإجمالي'), findsOneWidget);
      final totalText = find.text('${ltrIsolate('6.50')} د.أ');
      expect(totalText, findsOneWidget);
      // 04: label-sm muted label, headline-lg text-primary total.
      final label = tester.widget<Text>(find.text('الإجمالي'));
      expect(label.style?.fontSize, 10);
      expect(label.style?.color, AppPalette.textMuted);
      final value = tester.widget<Text>(totalText);
      expect(value.style?.fontSize, 22);
      expect(value.style?.fontWeight, FontWeight.w700);
      expect(value.style?.color, AppPalette.textPrimary);
      expect(
        tester.getCenter(find.text('الإجمالي')).dx,
        greaterThan(tester.getCenter(find.byType(AppButton)).dx),
      );

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(StickyCtaBar),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, AppPalette.surface);
      expect(decoration.border!.top.color, AppPalette.border);
      expect(decoration.boxShadow, isNotEmpty);
    });

    testWidgets('without a total the CTA fills the width', (tester) async {
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        bottomBar: StickyCtaBar(
          cta: AppButton.primary(label: 'Save', onPressed: () {}, expand: true),
        ),
      );
      expect(find.text('Total'), findsNothing);
      expect(tester.getSize(find.byType(AppButton)).width, 800 - 32);
    });

    testWidgets('shows the footnote under the row', (tester) async {
      await pumpWidgetInApp(
        tester,
        bottomBar: StickyCtaBar(
          total: price,
          cta: AppButton.primary(label: 'ادفع الآن', onPressed: () {}),
          footnote: const Text('دفع آمن ومشفّر'),
        ),
      );
      expect(
        tester.getTopLeft(find.text('دفع آمن ومشفّر')).dy,
        greaterThan(tester.getBottomLeft(find.byType(AppButton)).dy),
      );
    });

    testWidgets('respects the bottom safe area', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 102);
      addTearDown(tester.view.resetPadding);
      await pumpWidgetInApp(
        tester,
        bottomBar: StickyCtaBar(
          cta: AppButton.primary(label: 'a', onPressed: () {}),
        ),
      );
      final dpr = tester.view.devicePixelRatio;
      final barBottom = tester.getBottomLeft(find.byType(StickyCtaBar)).dy;
      final buttonBottom = tester.getBottomLeft(find.byType(AppButton)).dy;
      expect(barBottom - buttonBottom, 16 + 102 / dpr);
    });
  });

  group('AppToast', () {
    testWidgets('shows a navy pill with the message, replacing the last', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: Builder(
          builder: (context) => AppButton.primary(
            label: 'copy',
            onPressed: () {
              AppToast.show(context, 'تم النسخ', icon: Icons.check);
            },
          ),
        ),
      );
      await tester.tap(find.text('copy'));
      await tester.pump();
      await tester.tap(find.text('copy'));
      await tester.pumpAndSettle();

      expect(find.text('تم النسخ'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.backgroundColor, AppPalette.navyDark);
      expect(bar.shape, isA<StadiumBorder>());
      expect(bar.behavior, SnackBarBehavior.floating);

      await tester.pump(AppToast.defaultDuration);
      await tester.pumpAndSettle();
      expect(find.text('تم النسخ'), findsNothing);
    });
  });
}
