import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/copy_row.dart';
import 'package:jawroam_app/core/widgets/device_compat_row.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

/// Records what the app puts on the clipboard.
List<String> _captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

void main() {
  group('CopyRow', () {
    testWidgets('boxed: label, LTR value, helper and the copy pill', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const CopyRow(
          label: 'رقم المرجع',
          value: '482913',
          helper: 'اكتبه بخانة الملاحظات',
          helperIsWarning: true,
        ),
      );
      expect(find.text('رقم المرجع'), findsOneWidget);
      expect(find.text('نسخ'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('اكتبه بخانة الملاحظات')).style!.color,
        AppPalette.error,
      );
      final value = find.text('482913');
      expect(
        tester
            .widget<Directionality>(
              find
                  .ancestor(of: value, matching: find.byType(Directionality))
                  .first,
            )
            .textDirection,
        TextDirection.ltr,
      );
    });

    testWidgets('copies without bidi marks and shows the toast', (
      tester,
    ) async {
      final copied = _captureClipboard(tester);
      await pumpWidgetInApp(
        tester,
        child: CopyRow(
          label: 'المبلغ',
          value: '${ltrIsolate('8.55')} د.أ',
          copyValue: '‎${ltrIsolate('8.55')}‏',
          ltr: false,
        ),
      );
      await tester.tap(find.text('نسخ'));
      await tester.pump();
      expect(copied, ['8.55']);
      expect(find.text('تم النسخ'), findsOneWidget);
      expect(find.text('انتسخ'), findsOneWidget);

      await tester.pump(CopyRow.checkDuration);
      expect(find.text('نسخ'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('the whole box copies, and the value is copied by default', (
      tester,
    ) async {
      final copied = _captureClipboard(tester);
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: CopyRow(label: 'Alias', value: ltrIsolate('JAWROAM')),
      );
      await tester.tap(find.text('Alias'));
      await tester.pump();
      expect(copied, ['JAWROAM']);
      expect(find.text('Copied'), findsNWidgets(2));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('inline: copy icon turns into a check for a moment', (
      tester,
    ) async {
      final copied = _captureClipboard(tester);
      await pumpWidgetInApp(
        tester,
        child: const SizedBox(
          width: 340,
          child: CopyRow.inline(label: 'رقم المرجع', value: '482913'),
        ),
      );
      expect(find.byIcon(Symbols.content_copy), findsOneWidget);
      await tester.tap(find.text('482913'));
      await tester.pump();
      expect(copied, ['482913']);
      expect(find.byIcon(Symbols.check), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Symbols.check)).color,
        AppPalette.success,
      );
      await tester.pump(CopyRow.checkDuration);
      expect(find.byIcon(Symbols.content_copy), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });

    testWidgets('semantics: one button with label and value', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: CopyRow(label: 'Reference', value: ltrIsolate('482913')),
      );
      expect(
        find.bySemanticsLabel('Reference: 482913, tap to copy'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('DeviceCompatRow', () {
    testWidgets('supported: one green line with the device name', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const DeviceCompatRow(
          variant: CompatBannerVariant.supported,
          deviceName: 'iPhone 15 Pro',
        ),
      );
      expect(find.text('جهازك iPhone 15 Pro بيدعم eSIM'), findsOneWidget);
      expect(find.byIcon(Symbols.check_circle), findsOneWidget);
      final box = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(DeviceCompatRow),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (box.decoration! as BoxDecoration).color,
        AppPalette.successSurface,
      );
    });

    testWidgets('unsupported: amber title and hint, never a link', (
      tester,
    ) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: DeviceCompatRow(
          variant: CompatBannerVariant.unsupported,
          onCheck: () => taps++,
        ),
      );
      expect(find.text('جهازك ما بيدعم eSIM'), findsOneWidget);
      expect(
        find.text('تأكد إنك بتشتري لجهاز ثاني بيدعم eSIM'),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.text('جهازك ما بيدعم eSIM')).style!.color,
        AppPalette.warningText,
      );
      expect(find.text('افحص'), findsNothing);
      await tester.tap(find.byType(DeviceCompatRow));
      expect(taps, 0);
    });

    testWidgets('unknown: "Check" opens the device check; mirrors in RTL', (
      tester,
    ) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        child: DeviceCompatRow(
          variant: CompatBannerVariant.unknown,
          onCheck: () => taps++,
        ),
      );
      expect(find.text('هل جهازك بيدعم eSIM؟'), findsOneWidget);
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);
      await tester.tap(find.text('افحص'));
      expect(taps, 1);

      await pumpWidgetInApp(
        tester,
        locale: const Locale('en'),
        child: DeviceCompatRow(
          variant: CompatBannerVariant.unknown,
          onCheck: () => taps++,
        ),
      );
      expect(find.text('Check'), findsOneWidget);
      expect(find.byIcon(Symbols.chevron_right), findsOneWidget);
    });

    testWidgets('unknown without the device check: no link', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const DeviceCompatRow(variant: CompatBannerVariant.unknown),
      );
      expect(find.text('افحص'), findsNothing);
    });
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('copy and compat rows, ${locale.languageCode}', (
        tester,
      ) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(390, 640) * goldenPixelRatio;
        final ar = locale.languageCode == 'ar';
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    CopyRow(
                      label: ar ? 'اسم المستخدم (CliQ Alias)' : 'CliQ alias',
                      value: 'JAWROAM',
                    ),
                    const SizedBox(height: 8),
                    CopyRow(
                      label: ar ? 'المبلغ' : 'Amount',
                      value: ar
                          ? '${ltrIsolate('8.55')} د.أ'
                          : '${ltrIsolate('8.55')} JOD',
                      ltr: false,
                      helper: ar
                          ? 'حوّل المبلغ بالزبط'
                          : 'Send the exact amount',
                    ),
                    const SizedBox(height: 8),
                    CopyRow(
                      label: ar ? 'رقم المرجع' : 'Reference',
                      value: '482913',
                      helper: ar
                          ? 'اكتبه بخانة الملاحظات أو الغرض بتطبيق البنك'
                          : 'Write it in the note in your bank app',
                      helperIsWarning: true,
                    ),
                    const SizedBox(height: 12),
                    CopyRow.inline(
                      label: ar ? 'رقم المرجع' : 'Reference',
                      value: '482913',
                    ),
                    const SizedBox(height: 12),
                    const DeviceCompatRow(
                      variant: CompatBannerVariant.supported,
                      deviceName: 'iPhone 15 Pro',
                    ),
                    const SizedBox(height: 12),
                    const DeviceCompatRow(
                      variant: CompatBannerVariant.unsupported,
                    ),
                    const SizedBox(height: 12),
                    DeviceCompatRow(
                      variant: CompatBannerVariant.unknown,
                      onCheck: () {},
                    ),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/copy_compat_rows_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
