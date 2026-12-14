import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/app_bottom_sheet.dart';
import 'package:jawroam_app/core/widgets/confirm_dialog.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/widget_test_app.dart';

/// A button that runs [onTap] with a context under the app.
Widget _opener(void Function(BuildContext) onTap) => Builder(
  builder: (context) =>
      TextButton(onPressed: () => onTap(context), child: const Text('open')),
);

BoxDecoration _cardDecoration(WidgetTester tester) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: find.byType(SelectableOptionCard),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  group('AppBottomSheet', () {
    testWidgets('24 top radius, 40×4 handle, title, close, navy scrim', (
      tester,
    ) async {
      String? result = 'unset';
      await pumpWidgetInApp(
        tester,
        child: _opener((context) async {
          result = await showAppSheet<String>(
            context: context,
            title: 'اللغة',
            child: const Text('content'),
          );
        }),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('اللغة'), findsOneWidget);
      expect(find.text('content'), findsOneWidget);

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AppBottomSheet),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect(
        decoration.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(24)),
      );
      expect(decoration.color, AppPalette.surface);
      expect(decoration.boxShadow, isNotEmpty);

      final handle = find.byKey(const ValueKey('sheetHandle'));
      expect(tester.getSize(handle), const Size(40, 4));

      final barrier = tester.widget<ModalBarrier>(
        find.byType(ModalBarrier).last,
      );
      expect(barrier.color, AppPalette.navyDark.withValues(alpha: 0.5));

      // RTL: title on the right, close on the left.
      final close = find.byTooltip('إغلاق');
      expect(close, findsOneWidget);
      expect(
        tester.getCenter(close).dx,
        lessThan(tester.getCenter(find.text('اللغة')).dx),
      );

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(AppBottomSheet), findsNothing);
      expect(result, isNull);
    });

    testWidgets('returns what the content pops', (tester) async {
      String? result;
      await pumpWidgetInApp(
        tester,
        child: _opener((context) async {
          result = await showAppSheet<String>(
            context: context,
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).pop('en'),
                child: const Text('English'),
              ),
            ),
          );
        }),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(result, 'en');
    });

    testWidgets('no title row when there is no title or close', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _opener(
          (context) => showAppSheet<void>(
            context: context,
            showClose: false,
            child: const Text('content'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(IconButton), findsNothing);
    });
  });

  group('SelectableOptionCard', () {
    testWidgets('selected: 2px accent border on #F0FDFA, filled radio', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'واتساب',
          badge: 'مُستحسن',
          subtitle: 'بيوصلك حتى لو كنت برا الأردن',
          selected: true,
          onTap: () {},
        ),
      );
      final d = _cardDecoration(tester);
      expect(d.color, const Color(0xFFF0FDFA));
      final border = d.border! as Border;
      expect(border.top.color, AppPalette.accent);
      expect(border.top.width, 2);
      expect(d.borderRadius, const BorderRadius.all(Radius.circular(12)));
      expect(find.byKey(const ValueKey('optionRadioDot')), findsOneWidget);
      expect(find.text('مُستحسن'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(SelectableOptionCard)),
        matchesSemantics(
          hasCheckedState: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          label: 'واتساب\nمُستحسن\nبيوصلك حتى لو كنت برا الأردن',
        ),
      );
    });

    testWidgets('not selected: 1px border on white, empty radio, taps', (
      tester,
    ) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'رسالة نصية SMS',
          selected: false,
          onTap: () => taps++,
        ),
      );
      final d = _cardDecoration(tester);
      expect(d.color, AppPalette.surface);
      final border = d.border! as Border;
      expect(border.top.color, AppPalette.border);
      expect(border.top.width, 1);
      expect(find.byKey(const ValueKey('optionRadioDot')), findsNothing);

      await tester.tap(find.text('رسالة نصية SMS'));
      expect(taps, 1);
    });

    testWidgets('body shows only while selected', (tester) async {
      Future<void> pump(bool selected) => pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'CliQ',
          selected: selected,
          onTap: () {},
          body: const Text('alias: JAWROAM'),
        ),
      );
      await pump(false);
      expect(find.text('alias: JAWROAM'), findsNothing);
      await pump(true);
      expect(find.text('alias: JAWROAM'), findsOneWidget);
    });

    testWidgets('disabled: dimmed and not tappable', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'CliQ',
          subtitle: 'متاح داخل الأردن فقط',
          selected: false,
          enabled: false,
          onTap: () => taps++,
        ),
      );
      await tester.tap(find.text('CliQ'));
      expect(taps, 0);
      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(SelectableOptionCard),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, 0.5);
    });

    testWidgets('check indicator (11.3) shows only when selected', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'العربية',
          selected: true,
          indicator: OptionIndicator.check,
          onTap: () {},
        ),
      );
      expect(find.byKey(const ValueKey('optionCheck')), findsOneWidget);
      expect(find.byKey(const ValueKey('optionRadio')), findsNothing);

      await pumpWidgetInApp(
        tester,
        child: SelectableOptionCard(
          title: 'English',
          titleDirection: TextDirection.ltr,
          selected: false,
          indicator: OptionIndicator.check,
          onTap: () {},
        ),
      );
      expect(find.byKey(const ValueKey('optionCheck')), findsNothing);
    });

    testWidgets('RTL: indicator on the left, leading on the right', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: SizedBox(
          width: 360,
          child: SelectableOptionCard(
            title: 'واتساب',
            leading: const Icon(Symbols.sms),
            selected: true,
            onTap: () {},
          ),
        ),
      );
      final card = tester.getRect(find.byType(SelectableOptionCard));
      expect(
        tester.getCenter(find.byKey(const ValueKey('optionRadio'))).dx,
        lessThan(card.center.dx),
      );
      expect(
        tester.getCenter(find.byIcon(Symbols.sms)).dx,
        greaterThan(card.center.dx),
      );
    });
  });

  group('ConfirmDialog', () {
    Future<bool?> run(
      WidgetTester tester,
      Future<void> Function() action, {
      bool destructive = true,
    }) async {
      bool? result;
      await pumpWidgetInApp(
        tester,
        child: _opener((context) async {
          result = await showConfirmDialog(
            context: context,
            title: 'تسجيل الخروج؟',
            message: 'رح تحتاج تسجل دخولك مرة ثانية.',
            confirmLabel: 'تسجيل الخروج',
            icon: Symbols.logout,
            destructive: destructive,
          );
        }),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await action();
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('confirm returns true', (tester) async {
      final result = await run(
        tester,
        () => tester.tap(find.text('تسجيل الخروج')),
      );
      expect(result, isTrue);
      expect(find.byType(ConfirmDialog), findsNothing);
    });

    testWidgets('cancel returns false', (tester) async {
      final result = await run(tester, () => tester.tap(find.text('إلغاء')));
      expect(result, isFalse);
    });

    testWidgets('tapping the scrim returns false', (tester) async {
      final result = await run(tester, () => tester.tapAt(const Offset(5, 5)));
      expect(result, isFalse);
    });

    testWidgets('layout: radius 12, red icon circle, navy scrim', (
      tester,
    ) async {
      await run(tester, () async {
        final box = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(ConfirmDialog),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(
          (box.decoration as BoxDecoration).borderRadius,
          const BorderRadius.all(Radius.circular(12)),
        );
        final icon = tester.widget<Icon>(find.byIcon(Symbols.logout));
        expect(icon.color, AppPalette.error);
        final barrier = tester.widget<ModalBarrier>(
          find.byType(ModalBarrier).last,
        );
        expect(barrier.color, AppPalette.navyDark.withValues(alpha: 0.5));
        // Confirm above cancel.
        expect(
          tester.getCenter(find.text('تسجيل الخروج')).dy,
          lessThan(tester.getCenter(find.text('إلغاء')).dy),
        );
        await tester.tap(find.text('إلغاء'));
      });
    });
  });
}
