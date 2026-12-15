// Color tokens from docs/PLAN.md §2.1.

import 'package:flutter/material.dart';

/// Raw color tokens. Prefer [AppColors.of] in widgets so colors come from
/// the theme; use these constants only where no [BuildContext] exists.
abstract final class AppPalette {
  /// Primary buttons, titles, selected duration chip, app-bar icons.
  static const Color primary = Color(0xFF0B325E);

  /// Pressed primary, gradients.
  static const Color primaryDark = Color(0xFF001D3E);

  /// Body headings, toasts, scrims (50–60%). Also called navyDark.
  static const Color textPrimary = Color(0xFF0A2540);

  /// Links, active tab, outline accents, list icons.
  static const Color secondary = Color(0xFF006972);

  /// Selected card border, focus ring, gauge end.
  static const Color accent = Color(0xFF00A6B4);

  /// Spinners, unread dot, OTP active box.
  static const Color cyanLight = Color(0xFF00B4D8);

  /// Background of a selected card or option.
  static const Color selectedTint = Color(0xFFF0FDFA);

  /// Compat-unknown banner, install-steps row.
  static const Color cyanTint = Color(0xFFE6F7F9);

  /// Unread notification (use at 15%).
  static const Color secondaryContainer = Color(0xFF74EEFD);

  /// Empty-state circles, promo chip (use at 30–40%).
  static const Color secondaryFixed = Color(0xFF8CF2FF);

  /// "Best value" badge (text in [primary]).
  static const Color gold = Color(0xFFE5A93C);

  /// Badge variant, decorative.
  static const Color goldGlow = Color(0xFFF7CA65);

  /// Scaffold.
  static const Color background = Color(0xFFF7FAFD);

  /// Cards, sheets, app bar, tab bar. Also called card.
  static const Color surface = Color(0xFFFFFFFF);

  /// Input fill, chips, copy rows.
  static const Color surfaceLow = Color(0xFFF1F4F7);

  /// Bell button, flag circles.
  static const Color surfaceContainer = Color(0xFFEBEEF1);

  /// Disabled button background.
  static const Color surfaceHigh = Color(0xFFE5E8EB);

  /// Card and input borders, dividers, gauge track.
  static const Color border = Color(0xFFE2E8F0);

  /// Placeholders, inactive dots, checkbox border.
  static const Color outlineVariant = Color(0xFFC3C6D0);

  /// Long-form body text (legal pages).
  static const Color textBody = Color(0xFF43474F);

  /// Secondary text, inactive tabs.
  static const Color textMuted = Color(0xFF627D98);

  /// Active, supported, paid.
  static const Color success = Color(0xFF10B981);

  /// Background for success states.
  static const Color successSurface = Color(0xFFECFDF5);

  /// Text on [successSurface].
  static const Color successText = Color(0xFF065F46);

  /// Pending, not installed, unsupported.
  static const Color warning = Color(0xFFF59E0B);

  /// Background for warning states.
  static const Color warningSurface = Color(0xFFFFFBEB);

  /// Text on [warningSurface].
  static const Color warningText = Color(0xFF92400E);

  /// Darker alternative to [warningText] used in some frames.
  static const Color warningTextDeep = Color(0xFF604100);

  /// Expired, cancelled.
  static const Color expired = Color(0xFF64748B);

  /// Background for expired or cancelled states.
  static const Color expiredSurface = Color(0xFFF1F5F9);

  /// Errors, logout, delete, badge.
  static const Color error = Color(0xFFBA1A1A);

  /// Background for error states.
  static const Color errorContainer = Color(0xFFFFDAD6);

  /// WhatsApp button and support.
  static const Color whatsapp = Color(0xFF25D366);

  /// Alias of [textPrimary].
  static const Color navyDark = textPrimary;

  /// Alias of [surface].
  static const Color card = surface;

  /// Navy hero gradient: `#0B325E → #0A2540`.
  static const LinearGradient navyGradient = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [Color(0xFF0B325E), Color(0xFF0A2540)],
  );

  /// Usage gauge gradient: `#0B325E → #00A6B4`.
  static const LinearGradient usageGradient = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [Color(0xFF0B325E), Color(0xFF00A6B4)],
  );

  /// Splash radial gradient: `#0E3D70 → #0B325E → #06182C`, from Stitch 00:
  /// `radial-gradient(circle at 50% 35%, #0e3d70 0%, #0B325E 45%,
  /// #06182c 100%)`. CSS sizes the circle to the farthest corner, about 1.5×
  /// the width of a 390×844 phone.
  static const RadialGradient splashGradient = RadialGradient(
    center: Alignment(0, -0.3),
    radius: 1.5,
    colors: [Color(0xFF0E3D70), Color(0xFF0B325E), Color(0xFF06182C)],
    stops: [0, 0.45, 1],
  );
}

/// App color tokens exposed through the theme.
///
/// Read them with `AppColors.of(context)`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.primaryDark,
    required this.textPrimary,
    required this.secondary,
    required this.accent,
    required this.cyanLight,
    required this.selectedTint,
    required this.cyanTint,
    required this.secondaryContainer,
    required this.secondaryFixed,
    required this.gold,
    required this.goldGlow,
    required this.background,
    required this.surface,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.surfaceHigh,
    required this.border,
    required this.outlineVariant,
    required this.textBody,
    required this.textMuted,
    required this.success,
    required this.successSurface,
    required this.successText,
    required this.warning,
    required this.warningSurface,
    required this.warningText,
    required this.warningTextDeep,
    required this.expired,
    required this.expiredSurface,
    required this.error,
    required this.errorContainer,
    required this.whatsapp,
    required this.navyGradient,
    required this.usageGradient,
    required this.splashGradient,
  });

  /// The only theme the MVP ships.
  static const AppColors light = AppColors(
    primary: AppPalette.primary,
    primaryDark: AppPalette.primaryDark,
    textPrimary: AppPalette.textPrimary,
    secondary: AppPalette.secondary,
    accent: AppPalette.accent,
    cyanLight: AppPalette.cyanLight,
    selectedTint: AppPalette.selectedTint,
    cyanTint: AppPalette.cyanTint,
    secondaryContainer: AppPalette.secondaryContainer,
    secondaryFixed: AppPalette.secondaryFixed,
    gold: AppPalette.gold,
    goldGlow: AppPalette.goldGlow,
    background: AppPalette.background,
    surface: AppPalette.surface,
    surfaceLow: AppPalette.surfaceLow,
    surfaceContainer: AppPalette.surfaceContainer,
    surfaceHigh: AppPalette.surfaceHigh,
    border: AppPalette.border,
    outlineVariant: AppPalette.outlineVariant,
    textBody: AppPalette.textBody,
    textMuted: AppPalette.textMuted,
    success: AppPalette.success,
    successSurface: AppPalette.successSurface,
    successText: AppPalette.successText,
    warning: AppPalette.warning,
    warningSurface: AppPalette.warningSurface,
    warningText: AppPalette.warningText,
    warningTextDeep: AppPalette.warningTextDeep,
    expired: AppPalette.expired,
    expiredSurface: AppPalette.expiredSurface,
    error: AppPalette.error,
    errorContainer: AppPalette.errorContainer,
    whatsapp: AppPalette.whatsapp,
    navyGradient: AppPalette.navyGradient,
    usageGradient: AppPalette.usageGradient,
    splashGradient: AppPalette.splashGradient,
  );

  /// The [AppColors] of the nearest theme.
  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  /// Primary buttons, titles, selected duration chip, app-bar icons.
  final Color primary;

  /// Pressed primary, gradients.
  final Color primaryDark;

  /// Body headings, toasts, scrims (50–60%). Also called navyDark.
  final Color textPrimary;

  /// Links, active tab, outline accents, list icons.
  final Color secondary;

  /// Selected card border, focus ring, gauge end.
  final Color accent;

  /// Spinners, unread dot, OTP active box.
  final Color cyanLight;

  /// Background of a selected card or option.
  final Color selectedTint;

  /// Compat-unknown banner, install-steps row.
  final Color cyanTint;

  /// Unread notification (use at 15%).
  final Color secondaryContainer;

  /// Empty-state circles, promo chip (use at 30–40%).
  final Color secondaryFixed;

  /// "Best value" badge (text in [primary]).
  final Color gold;

  /// Badge variant, decorative.
  final Color goldGlow;

  /// Scaffold.
  final Color background;

  /// Cards, sheets, app bar, tab bar. Also called card.
  final Color surface;

  /// Input fill, chips, copy rows.
  final Color surfaceLow;

  /// Bell button, flag circles.
  final Color surfaceContainer;

  /// Disabled button background.
  final Color surfaceHigh;

  /// Card and input borders, dividers, gauge track.
  final Color border;

  /// Placeholders, inactive dots, checkbox border.
  final Color outlineVariant;

  /// Long-form body text (legal pages).
  final Color textBody;

  /// Secondary text, inactive tabs.
  final Color textMuted;

  /// Active, supported, paid.
  final Color success;

  /// Background for success states.
  final Color successSurface;

  /// Text on [successSurface].
  final Color successText;

  /// Pending, not installed, unsupported.
  final Color warning;

  /// Background for warning states.
  final Color warningSurface;

  /// Text on [warningSurface].
  final Color warningText;

  /// Darker alternative to [warningText] used in some frames.
  final Color warningTextDeep;

  /// Expired, cancelled.
  final Color expired;

  /// Background for expired or cancelled states.
  final Color expiredSurface;

  /// Errors, logout, delete, badge.
  final Color error;

  /// Background for error states.
  final Color errorContainer;

  /// WhatsApp button and support.
  final Color whatsapp;

  /// Navy hero gradient.
  final LinearGradient navyGradient;

  /// Data-usage gauge gradient.
  final LinearGradient usageGradient;

  /// Splash background.
  final RadialGradient splashGradient;

  /// Alias of [textPrimary].
  Color get navyDark => textPrimary;

  /// Alias of [surface].
  Color get card => surface;

  @override
  AppColors copyWith({
    Color? primary,
    Color? primaryDark,
    Color? textPrimary,
    Color? secondary,
    Color? accent,
    Color? cyanLight,
    Color? selectedTint,
    Color? cyanTint,
    Color? secondaryContainer,
    Color? secondaryFixed,
    Color? gold,
    Color? goldGlow,
    Color? background,
    Color? surface,
    Color? surfaceLow,
    Color? surfaceContainer,
    Color? surfaceHigh,
    Color? border,
    Color? outlineVariant,
    Color? textBody,
    Color? textMuted,
    Color? success,
    Color? successSurface,
    Color? successText,
    Color? warning,
    Color? warningSurface,
    Color? warningText,
    Color? warningTextDeep,
    Color? expired,
    Color? expiredSurface,
    Color? error,
    Color? errorContainer,
    Color? whatsapp,
    LinearGradient? navyGradient,
    LinearGradient? usageGradient,
    RadialGradient? splashGradient,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      textPrimary: textPrimary ?? this.textPrimary,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      cyanLight: cyanLight ?? this.cyanLight,
      selectedTint: selectedTint ?? this.selectedTint,
      cyanTint: cyanTint ?? this.cyanTint,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      secondaryFixed: secondaryFixed ?? this.secondaryFixed,
      gold: gold ?? this.gold,
      goldGlow: goldGlow ?? this.goldGlow,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceLow: surfaceLow ?? this.surfaceLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      textBody: textBody ?? this.textBody,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      successText: successText ?? this.successText,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      warningText: warningText ?? this.warningText,
      warningTextDeep: warningTextDeep ?? this.warningTextDeep,
      expired: expired ?? this.expired,
      expiredSurface: expiredSurface ?? this.expiredSurface,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      whatsapp: whatsapp ?? this.whatsapp,
      navyGradient: navyGradient ?? this.navyGradient,
      usageGradient: usageGradient ?? this.usageGradient,
      splashGradient: splashGradient ?? this.splashGradient,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      cyanLight: Color.lerp(cyanLight, other.cyanLight, t)!,
      selectedTint: Color.lerp(selectedTint, other.selectedTint, t)!,
      cyanTint: Color.lerp(cyanTint, other.cyanTint, t)!,
      secondaryContainer: Color.lerp(
        secondaryContainer,
        other.secondaryContainer,
        t,
      )!,
      secondaryFixed: Color.lerp(secondaryFixed, other.secondaryFixed, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldGlow: Color.lerp(goldGlow, other.goldGlow, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLow: Color.lerp(surfaceLow, other.surfaceLow, t)!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      textBody: Color.lerp(textBody, other.textBody, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      warningTextDeep: Color.lerp(warningTextDeep, other.warningTextDeep, t)!,
      expired: Color.lerp(expired, other.expired, t)!,
      expiredSurface: Color.lerp(expiredSurface, other.expiredSurface, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      whatsapp: Color.lerp(whatsapp, other.whatsapp, t)!,
      navyGradient: LinearGradient.lerp(navyGradient, other.navyGradient, t)!,
      usageGradient: LinearGradient.lerp(
        usageGradient,
        other.usageGradient,
        t,
      )!,
      splashGradient: RadialGradient.lerp(
        splashGradient,
        other.splashGradient,
        t,
      )!,
    );
  }
}
