// Whether the user's phone supports eSIM (PLAN §3 `CompatBanner`; Stitch 01,
// 02, 02a, 02b, 03a, 03b): a 48px strip with radius 8.
//
// - supported: green `check_circle`, "جهازك بيدعم eSIM" and the chevron
//   (decided 2026-12-24: no model and no "فحص جهاز آخر"; the frames name
//   the model).
// - varies: cyan `smartphone`, the model ("Galaxy S20"), "افحص". Neutral on
//   purpose: no region wording and no amber (decided 2026-12-24).
// - unknown: cyan `smartphone`, "هل جهازك بيدعم eSIM؟", "افحص".
// - unsupported: amber `warning`, "جهازك ما بيدعم eSIM", "فحص جهاز آخر".
//
// The frames disagree on the details (PLAN §1.3 "Stitch inconsistencies"):
// here every variant has a 20px icon (filled for supported and unsupported),
// a 12/500 message and a 12/600 action with an 18px chevron. The action is
// muted on supported (the chevron only), `secondary` on varies and unknown
// (a link, §0 #5) and `warningText` on unsupported.
//
// Without [CompatBanner.onCheck] there's no action and the strip isn't
// tappable.
//
// Feature-free: `DeviceCompatBanner` (features/device_check) picks the
// variant and wires the tap.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import '../../l10n/app_localizations.dart';

enum CompatBannerVariant { supported, varies, unknown, unsupported }

class CompatBanner extends StatelessWidget {
  const CompatBanner({
    super.key,
    required this.variant,
    this.deviceName,
    this.onCheck,
  });

  final CompatBannerVariant variant;

  /// The phone's model, such as "Galaxy S20": the varies message, and the
  /// unsupported one. Ignored for supported and unknown; varies without it
  /// reads as unknown.
  final String? deviceName;

  /// Opens the device check. `null` hides the action.
  final VoidCallback? onCheck;

  static const double height = 48;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final device = deviceName?.trim();
    final named = device != null && device.isNotEmpty;

    final (
      background,
      icon,
      iconColor,
      fill,
      textColor,
      message,
    ) = switch (variant) {
      CompatBannerVariant.supported => (
        colors.successSurface,
        Symbols.check_circle,
        colors.success,
        1.0,
        colors.successText,
        t.compatSupported,
      ),
      CompatBannerVariant.varies || CompatBannerVariant.unknown => (
        colors.cyanTint,
        Symbols.smartphone,
        colors.accent,
        0.0,
        colors.primary,
        variant == CompatBannerVariant.varies && named
            ? autoIsolate(device)
            : t.compatUnknown,
      ),
      CompatBannerVariant.unsupported => (
        colors.warningSurface,
        Symbols.warning,
        colors.warning,
        1.0,
        colors.warningText,
        named ? t.compatUnsupportedDevice(device) : t.compatUnsupported,
      ),
    };
    final (String? actionLabel, actionColor) = switch (variant) {
      CompatBannerVariant.varies ||
      CompatBannerVariant.unknown => (t.compatCheck, colors.secondary),
      CompatBannerVariant.supported => (null, colors.textMuted),
      CompatBannerVariant.unsupported => (
        t.compatCheckAnother,
        colors.warningText,
      ),
    };
    final radius = BorderRadius.circular(AppRadius.md);

    return Semantics(
      container: true,
      button: onCheck != null,
      label: onCheck == null || actionLabel == null
          ? message
          : [message, actionLabel].join(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? '، '
                  : ', ',
            ),
      onTap: onCheck,
      excludeSemantics: true,
      child: Material(
        color: background,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onCheck,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, fill: fill, color: iconColor),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMd.copyWith(
                        fontWeight: FontWeight.w500,
                        color: textColor,
                      ),
                    ),
                  ),
                  if (onCheck != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    if (actionLabel != null) ...[
                      Text(
                        actionLabel,
                        style: AppTextStyles.labelMd.copyWith(
                          color: actionColor,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    // Mirrors itself (`matchTextDirection`): left in Arabic,
                    // right in English.
                    Icon(Symbols.chevron_right, size: 18, color: actionColor),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
