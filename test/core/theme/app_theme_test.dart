import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/theme/app_shadows.dart';
import 'package:jawroam_app/core/theme/app_text_styles.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/theme/app_tokens.dart';

void main() {
  const ar = Locale('ar');
  const en = Locale('en');
  final theme = AppTheme.light(ar);

  test('ColorScheme maps PLAN §2.1 colors', () {
    final s = theme.colorScheme;
    expect(s.primary, const Color(0xFF0B325E));
    expect(s.secondary, const Color(0xFF006972));
    expect(s.tertiary, const Color(0xFFE5A93C));
    expect(s.error, const Color(0xFFBA1A1A));
    expect(s.surface, const Color(0xFFFFFFFF));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF7FAFD));
  });

  void checkScale(TextTheme t, String family, List<String> fallback) {
    void check(TextStyle? s, double size, double line, FontWeight w) {
      expect(s?.fontSize, size);
      expect(s!.height! * size, closeTo(line, 0.001));
      expect(s.fontWeight, w);
      expect(s.fontFamily, family);
      expect(s.fontFamilyFallback, fallback);
    }

    check(t.displaySmall, 32, 38, FontWeight.w700);
    check(t.headlineLarge, 28, 36, FontWeight.w700);
    check(t.headlineMedium, 22, 30, FontWeight.w700);
    check(t.titleLarge, 18, 26, FontWeight.w600);
    check(t.bodyLarge, 16, 24, FontWeight.w400);
    check(t.bodyMedium, 14, 20, FontWeight.w400);
    check(t.labelLarge, 14, 20, FontWeight.w600);
    check(t.labelMedium, 12, 16, FontWeight.w600);
    check(t.labelSmall, 10, 14, FontWeight.w500);
  }

  test('Arabic: TextTheme uses IBM Plex Sans Arabic, Latin as fallback', () {
    checkScale(theme.textTheme, 'IBM Plex Sans Arabic', ['IBM Plex Sans']);
    expect(
      theme.appBarTheme.titleTextStyle?.fontFamily,
      'IBM Plex Sans Arabic',
    );
  });

  test('English: TextTheme uses IBM Plex Sans, Arabic as fallback', () {
    final enTheme = AppTheme.light(en);
    checkScale(enTheme.textTheme, 'IBM Plex Sans', ['IBM Plex Sans Arabic']);
    expect(enTheme.appBarTheme.titleTextStyle?.fontFamily, 'IBM Plex Sans');
  });

  test('Colors and tokens are the same in both locales', () {
    final enTheme = AppTheme.light(en);
    expect(enTheme.colorScheme, theme.colorScheme);
    expect(enTheme.extension<AppColors>(), same(AppColors.light));
    expect(enTheme.extension<AppShadows>(), same(AppShadows.light));
  });

  test('AppFonts picks the family by language code', () {
    expect(AppFonts.familyFor(ar), 'IBM Plex Sans Arabic');
    expect(AppFonts.fallbackFor(ar), ['IBM Plex Sans']);
    expect(AppFonts.familyFor(en), 'IBM Plex Sans');
    expect(AppFonts.fallbackFor(en), ['IBM Plex Sans Arabic']);
    expect(
      AppFonts.familyFor(const Locale('ar', 'JO')),
      'IBM Plex Sans Arabic',
    );
  });

  testWidgets('A Text with a bare scale style inherits the locale family', (
    tester,
  ) async {
    for (final (locale, family) in [
      (ar, 'IBM Plex Sans Arabic'),
      (en, 'IBM Plex Sans'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(locale),
          home: Material(child: Text('x', style: AppTextStyles.labelMd)),
        ),
      );
      // Switching theme animates; wait for it to finish.
      await tester.pumpAndSettle();
      final rich = tester.widget<RichText>(find.byType(RichText).last);
      expect(rich.text.style?.fontFamily, family);
      expect(rich.text.style?.fontSize, 12);
    }
  });

  test('Spacing and radius tokens match PLAN §2.3–2.4', () {
    expect(
      [
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ],
      [4, 8, 16, 20, 24],
    );
    expect(AppSpacing.minTouchTarget, 48);
    expect(
      [AppRadius.sm, AppRadius.md, AppRadius.lg, AppRadius.xl, AppRadius.sheet],
      [4, 8, 12, 16, 24],
    );
  });

  test('ThemeExtensions are registered and lerp', () {
    final colors = theme.extension<AppColors>();
    final shadows = theme.extension<AppShadows>();
    expect(colors, isNotNull);
    expect(shadows, isNotNull);
    expect(colors!.accent, const Color(0xFF00A6B4));
    expect(colors.whatsapp, const Color(0xFF25D366));
    expect(shadows!.l1, hasLength(2));
    expect(colors.lerp(colors, 0.5).primary, colors.primary);
    expect(shadows.lerp(shadows, 0.5).l3, hasLength(1));
    expect(colors.copyWith(gold: Colors.red).gold, Colors.red);
  });

  testWidgets('AppColors.of and AppShadows.of read the theme', (tester) async {
    late AppColors colors;
    late AppShadows shadows;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            colors = AppColors.of(context);
            shadows = AppShadows.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(colors.primary, AppPalette.primary);
    expect(shadows.stickyFooter, hasLength(1));
  });
}
