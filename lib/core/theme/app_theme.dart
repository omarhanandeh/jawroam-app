// ThemeData built from the tokens in docs/PLAN.md §2.

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_shadows.dart';
import 'app_text_styles.dart';
import 'app_tokens.dart';

abstract final class AppTheme {
  /// The [ColorScheme] mapped from [AppPalette].
  static const ColorScheme colorScheme = ColorScheme.light(
    primary: AppPalette.primary,
    onPrimary: Colors.white,
    primaryContainer: AppPalette.primaryDark,
    onPrimaryContainer: Colors.white,
    secondary: AppPalette.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppPalette.secondaryContainer,
    onSecondaryContainer: AppPalette.textPrimary,
    secondaryFixed: AppPalette.secondaryFixed,
    tertiary: AppPalette.gold,
    onTertiary: AppPalette.primary,
    error: AppPalette.error,
    onError: Colors.white,
    errorContainer: AppPalette.errorContainer,
    onErrorContainer: AppPalette.error,
    surface: AppPalette.surface,
    onSurface: AppPalette.textPrimary,
    onSurfaceVariant: AppPalette.textMuted,
    surfaceContainerLowest: AppPalette.surface,
    surfaceContainerLow: AppPalette.surfaceLow,
    surfaceContainer: AppPalette.surfaceContainer,
    surfaceContainerHigh: AppPalette.surfaceHigh,
    outline: AppPalette.outlineVariant,
    outlineVariant: AppPalette.border,
    scrim: AppPalette.textPrimary,
    shadow: AppPalette.textPrimary,
  );

  /// The app's light theme for [locale].
  ///
  /// Arabic uses IBM Plex Sans Arabic with IBM Plex Sans as fallback; other
  /// locales use IBM Plex Sans with IBM Plex Sans Arabic as fallback.
  static ThemeData light(Locale locale) {
    const scheme = colorScheme;
    final textTheme = AppTextStyles.textTheme(locale, AppPalette.textPrimary);
    const buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.rLg);
    const buttonSize = Size(
      AppSpacing.minTouchTarget,
      AppSpacing.minTouchTarget,
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.md);

    OutlineInputBorder inputBorder(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: AppRadius.rLg,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppFonts.familyFor(locale),
      fontFamilyFallback: AppFonts.fallbackFor(locale),
      textTheme: textTheme,
      scaffoldBackgroundColor: AppPalette.background,
      dividerColor: AppPalette.border,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: const [AppColors.light, AppShadows.light],
      appBarTheme: AppBarTheme(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppPalette.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: AppSpacing.appBarHeight,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppPalette.primary,
        ),
        iconTheme: const IconThemeData(color: AppPalette.primary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.surfaceHigh,
          disabledForegroundColor: AppPalette.textMuted,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.surfaceHigh,
          disabledForegroundColor: AppPalette.textMuted,
          elevation: 0,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.primary,
          side: const BorderSide(color: AppPalette.border),
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.secondary,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.surfaceLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppPalette.outlineVariant,
        ),
        labelStyle: textTheme.labelLarge?.copyWith(color: AppPalette.textMuted),
        border: inputBorder(AppPalette.border),
        enabledBorder: inputBorder(AppPalette.border),
        focusedBorder: inputBorder(AppPalette.accent, 2),
        errorBorder: inputBorder(AppPalette.error),
        focusedErrorBorder: inputBorder(AppPalette.error, 2),
        disabledBorder: inputBorder(AppPalette.border),
      ),
      cardTheme: const CardThemeData(
        color: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.rLg,
          side: BorderSide(color: AppPalette.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppPalette.surfaceLow,
        selectedColor: AppPalette.primary,
        labelStyle: textTheme.labelMedium,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.rFull),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppPalette.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.rSheet),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.rXl),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppPalette.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.rLg),
      ),
      dividerTheme: const DividerThemeData(
        color: AppPalette.border,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: AppSpacing.tabBarHeight,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final color = states.contains(WidgetState.selected)
              ? AppPalette.secondary
              : AppPalette.textMuted;
          return textTheme.labelSmall?.copyWith(color: color);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final color = states.contains(WidgetState.selected)
              ? AppPalette.secondary
              : AppPalette.textMuted;
          return IconThemeData(color: color);
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.cyanLight,
        linearTrackColor: AppPalette.border,
      ),
      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: AppPalette.outlineVariant, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.rSm),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppPalette.primary
              : Colors.transparent,
        ),
      ),
    );
  }
}
