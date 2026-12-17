// Whether the user's phone supports eSIM, as checkout shows it (PLAN §3
// `DeviceCompatRow`; Stitch 04 and 04a). Purchase is never blocked: the
// customer may be buying for another phone (PLAN §0 #10).
//
// - supported (04): one line on `successSurface` with a 20% `success`
//   border, radius 12, 14 × 10 padding, a filled 20px `check_circle` and a
//   12/700 message.
// - unsupported (04a): `warningSurface` with a 30% `warning` border, 14px
//   padding, a filled 24px `warning`, a 14/700 `warningText` title and a
//   14/400 muted line.
// - unknown (what the MVP always shows; no frame): the 04a layout on
//   `cyanTint` with an `accent` `smartphone` and a `primary` title, plus the
//   "افحص" link when [DeviceCompatRow.onCheck] is set.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'compat_banner.dart' show CompatBannerVariant;

export 'compat_banner.dart' show CompatBannerVariant;

class DeviceCompatRow extends StatelessWidget {
  const DeviceCompatRow({
    super.key,
    required this.variant,
    this.deviceName,
    this.onCheck,
  });

  final CompatBannerVariant variant;

  /// The phone's model, such as "iPhone 15 Pro", when it's known.
  final String? deviceName;

  /// Opens the device check (unknown only). `null` hides the link.
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final device = deviceName?.trim();
    final named = device != null && device.isNotEmpty;
    final radius = BorderRadius.circular(AppRadius.lg);

    if (variant == CompatBannerVariant.supported) {
      final message = named
          ? t.compatSupportedDevice(device)
          : t.compatSupported;
      return Semantics(
        container: true,
        label: message,
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.successSurface,
            borderRadius: radius,
            border: Border.all(color: colors.success.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(
                Symbols.check_circle,
                size: 20,
                fill: 1,
                color: colors.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: AppTextStyles.labelMd.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final unsupported = variant == CompatBannerVariant.unsupported;
    final (
      background,
      borderColor,
      icon,
      iconColor,
      fill,
      titleColor,
    ) = unsupported
        ? (
            colors.warningSurface,
            colors.warning.withValues(alpha: 0.3),
            Symbols.warning,
            colors.warning,
            1.0,
            colors.warningText,
          )
        : (
            colors.cyanTint,
            colors.accent.withValues(alpha: 0.3),
            Symbols.smartphone,
            colors.accent,
            0.0,
            colors.primary,
          );
    final title = unsupported
        ? (named ? t.compatUnsupportedDevice(device) : t.compatUnsupported)
        : t.compatUnknown;
    final subtitle = unsupported
        ? t.checkoutDeviceUnsupportedHint
        : t.checkoutDeviceUnknownHint;
    final check = unsupported ? null : onCheck;
    final separator = Localizations.localeOf(context).languageCode == 'ar'
        ? '، '
        : ', ';

    return Semantics(
      container: true,
      button: check != null,
      label: [
        title,
        subtitle,
        if (check != null) t.compatCheck,
      ].join(separator),
      onTap: check,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: check,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 24, fill: fill, color: iconColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodyMd.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (check != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          t.compatCheck,
                          style: AppTextStyles.labelMd.copyWith(
                            color: colors.secondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        // Mirrors itself (`matchTextDirection`): left in Arabic,
                        // right in English.
                        Icon(
                          Symbols.chevron_right,
                          size: 18,
                          color: colors.secondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
