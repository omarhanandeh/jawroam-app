import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';

import '../../helpers/widget_test_app.dart';

Material _material(WidgetTester tester) => tester.widget<Material>(
  find.descendant(of: find.byType(AppButton), matching: find.byType(Material)),
);

void main() {
  testWidgets('is 48 high with radius 12 and calls onPressed on tap', (
    tester,
  ) async {
    var taps = 0;
    await pumpWidgetInApp(
      tester,
      child: AppButton.primary(label: 'ادفع الآن', onPressed: () => taps++),
    );

    expect(tester.getSize(find.byType(AppButton)).height, 48);
    final shape = _material(tester).shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, const BorderRadius.all(Radius.circular(12)));
    expect(_material(tester).color, AppPalette.primary);

    await tester.tap(find.text('ادفع الآن'));
    expect(taps, 1);
  });

  testWidgets('scales to 0.98 while pressed', (tester) async {
    await pumpWidgetInApp(
      tester,
      child: AppButton.primary(label: 'Go', onPressed: () {}),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    expect(scale(), 1);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppButton)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), AppButton.pressedScale);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
  });

  testWidgets('disabled: grey, muted text and no taps', (tester) async {
    await pumpWidgetInApp(
      tester,
      child: const AppButton.primary(label: 'متابعة', onPressed: null),
    );

    expect(_material(tester).color, AppPalette.surfaceHigh);
    final text = tester.widget<Text>(find.text('متابعة'));
    expect(text.style?.color, AppPalette.textMuted);
    expect(
      tester.getSemantics(find.byType(AppButton)),
      matchesSemantics(
        label: 'متابعة',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
  });

  testWidgets('loading: spinner and default text, taps ignored', (
    tester,
  ) async {
    var taps = 0;
    await pumpWidgetInApp(
      tester,
      child: AppButton.primary(
        label: 'إرسال',
        onPressed: () => taps++,
        loading: true,
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('جاري الإرسال...'), findsOneWidget);
    expect(find.text('إرسال'), findsNothing);
    // Keeps its colour while loading, unlike disabled.
    expect(_material(tester).color, AppPalette.primary);

    await tester.tap(find.byType(AppButton));
    expect(taps, 0);
  });

  testWidgets('loading text follows the locale and can be overridden', (
    tester,
  ) async {
    await pumpWidgetInApp(
      tester,
      locale: const Locale('en'),
      child: AppButton.primary(label: 'Send', onPressed: () {}, loading: true),
    );
    expect(find.text('Sending…'), findsOneWidget);

    await pumpWidgetInApp(
      tester,
      locale: const Locale('en'),
      child: AppButton.primary(
        label: 'Send',
        onPressed: () {},
        loading: true,
        loadingLabel: 'Saving…',
      ),
    );
    expect(find.text('Saving…'), findsOneWidget);
  });

  group('icons', () {
    Future<void> pumpWithIcons(WidgetTester tester, Locale locale) {
      return pumpWidgetInApp(
        tester,
        locale: locale,
        child: AppButton.primary(
          label: 'Continue',
          onPressed: () {},
          leadingIcon: Icons.bolt,
          trailingIcon: Icons.arrow_forward,
          mirrorIconsInRtl: true,
        ),
      );
    }

    double x(WidgetTester tester, IconData icon) =>
        tester.getCenter(find.byIcon(icon)).dx;
    double labelX(WidgetTester tester) =>
        tester.getCenter(find.text('Continue')).dx;
    // Whether the glyph is drawn mirrored: a flip Transform above the icon,
    // or the icon's own matchTextDirection in RTL (one flip each; two cancel).
    bool mirrored(WidgetTester tester, IconData icon) {
      final finder = find.byIcon(icon);
      final flips = tester
          .widgetList<Transform>(
            find.ancestor(of: finder, matching: find.byType(Transform)),
          )
          .where((t) => t.transform.storage[0] < 0)
          .length;
      final rtl =
          Directionality.of(tester.element(finder)) == TextDirection.rtl;
      final self = icon.matchTextDirection && rtl ? 1 : 0;
      return (flips + self).isOdd;
    }

    testWidgets('LTR: leading on the left, trailing on the right', (
      tester,
    ) async {
      await pumpWithIcons(tester, const Locale('en'));
      expect(x(tester, Icons.bolt), lessThan(labelX(tester)));
      expect(x(tester, Icons.arrow_forward), greaterThan(labelX(tester)));
      expect(mirrored(tester, Icons.arrow_forward), isFalse);
    });

    testWidgets('RTL: sides swap and glyphs are mirrored', (tester) async {
      await pumpWithIcons(tester, const Locale('ar'));
      expect(x(tester, Icons.bolt), greaterThan(labelX(tester)));
      expect(x(tester, Icons.arrow_forward), lessThan(labelX(tester)));
      // arrow_forward mirrors itself and must not be flipped a second time;
      // bolt has no direction of its own, so the button flips it.
      expect(mirrored(tester, Icons.arrow_forward), isTrue);
      expect(mirrored(tester, Icons.bolt), isTrue);
    });

    testWidgets('RTL without mirrorIconsInRtl keeps the glyphs', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: AppButton.primary(
          label: 'Continue',
          onPressed: () {},
          leadingIcon: Icons.bolt,
        ),
      );
      expect(mirrored(tester, Icons.bolt), isFalse);
    });
  });

  // Styles from Stitch: secondary 06 "متابعة الطلب", text 04 "تغيير",
  // danger 11 "تسجيل الخروج", WhatsApp 11.6 "ابدأ المحادثة".
  testWidgets('variants match their Stitch styles', (tester) async {
    Future<(Color?, BorderSide, Color?)> styleOf(AppButton button) async {
      await pumpWidgetInApp(tester, child: button);
      final material = _material(tester);
      final side = (material.shape! as RoundedRectangleBorder).side;
      final text = tester.widget<Text>(find.text(button.label));
      return (material.color, side, text.style?.color);
    }

    final secondary = await styleOf(
      AppButton.secondary(label: 'a', onPressed: () {}),
    );
    expect(secondary.$1, AppPalette.surface);
    expect(secondary.$2.color, AppPalette.primary);
    expect(secondary.$2.width, 1.5);
    expect(secondary.$3, AppPalette.primary);

    final text = await styleOf(AppButton.text(label: 'a', onPressed: () {}));
    expect(text.$1, Colors.transparent);
    expect(text.$2, BorderSide.none);
    expect(text.$3, AppPalette.secondary);

    final danger = await styleOf(
      AppButton.danger(label: 'a', onPressed: () {}),
    );
    expect(danger.$1, AppPalette.errorContainer.withValues(alpha: 0.4));
    expect(danger.$2, BorderSide.none);
    expect(danger.$3, AppPalette.error);

    final whatsapp = await styleOf(
      AppButton.whatsapp(label: 'a', onPressed: () {}),
    );
    expect(whatsapp.$1, AppPalette.whatsapp);
    expect(whatsapp.$3, Colors.white);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('accentOutline: 40px teal outline (11 "تعديل الحساب")', (
    tester,
  ) async {
    await pumpWidgetInApp(
      tester,
      child: AppButton.accentOutline(
        label: 'تعديل الحساب',
        onPressed: () {},
        leadingIcon: Icons.edit,
      ),
    );
    // Drawn 40px high (the tap target is tested below).
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(AppButton),
              matching: find.byType(Material),
            ),
          )
          .height,
      40,
    );
    final material = _material(tester);
    final shape = material.shape! as RoundedRectangleBorder;
    expect(material.color, Colors.transparent);
    expect(shape.borderRadius, const BorderRadius.all(Radius.circular(12)));
    expect(shape.side.color, AppPalette.secondary);
    expect(shape.side.width, 1);
    final text = tester.widget<Text>(find.text('تعديل الحساب'));
    expect(text.style?.color, AppPalette.secondary);
    expect(text.style?.fontWeight, FontWeight.w500);
    expect(text.style?.fontSize, 14);
    expect(tester.widget<Icon>(find.byIcon(Icons.edit)).size, 16);
  });

  testWidgets('accentOutline has a 48×48 tap target around its 40px body', (
    tester,
  ) async {
    var taps = 0;
    await pumpWidgetInApp(
      tester,
      child: AppButton.accentOutline(label: 'Edit', onPressed: () => taps++),
    );
    final visual = tester.getRect(
      find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(Material),
      ),
    );
    final target = tester.getRect(find.byType(AppButton));
    expect(visual.height, 40);
    expect(target.height, 48);
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.center, visual.center);

    // 2px above and below the visible button: inside the padded target.
    await tester.tapAt(Offset(visual.center.dx, visual.top - 2));
    await tester.tapAt(Offset(visual.center.dx, visual.bottom + 2));
    expect(taps, 2);

    // Outside the 48px target: ignored.
    await tester.tapAt(Offset(visual.center.dx, target.top - 2));
    expect(taps, 2);

    // The semantics node covers the whole tap target.
    expect(tester.getSemantics(find.byType(AppButton)).rect.height, 48);
  });

  testWidgets('a narrow accentOutline is still 48px wide to tap', (
    tester,
  ) async {
    await pumpWidgetInApp(
      tester,
      child: AppButton.accentOutline(
        label: '',
        onPressed: () {},
        leadingIcon: Icons.edit,
      ),
    );
    final size = tester.getSize(find.byType(AppButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, 48);
  });

  testWidgets('other variants stay 48px high', (tester) async {
    await pumpWidgetInApp(
      tester,
      child: AppButton.secondary(label: 'a', onPressed: () {}),
    );
    expect(tester.getSize(find.byType(AppButton)).height, 48);
  });

  testWidgets('expand fills the width', (tester) async {
    await pumpWidgetInApp(
      tester,
      child: AppButton.primary(label: 'a', onPressed: () {}, expand: true),
    );
    expect(tester.getSize(find.byType(AppButton)).width, 800);
  });
}
