// The pieces of the device check (09, Stitch `1980073d`): this phone's card,
// the neutral card when it can't be matched, a brand's group of rows, and
// the `*#06#` card.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/bidi.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/pulse.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/device.dart';

/// The `*#06#` dial code that shows a phone's EID.
const String kEidDialCode = '*#06#';

/// [text] as spans, with each of [marks]' keys in [text] drawn in its
/// style. A key that's `*#06#` is drawn as a small LTR chip, white or
/// [chipColor].
List<InlineSpan> markedSpans(
  BuildContext context,
  String text,
  Map<String, TextStyle> marks, {
  Color? chipColor,
}) {
  final colors = AppColors.of(context);
  final spans = <InlineSpan>[];
  var rest = text;
  while (rest.isNotEmpty) {
    var at = -1;
    String? key;
    for (final candidate in marks.keys) {
      final i = rest.indexOf(candidate);
      if (i >= 0 && (at < 0 || i < at)) {
        at = i;
        key = candidate;
      }
    }
    if (key == null) {
      spans.add(TextSpan(text: rest));
      break;
    }
    if (at > 0) spans.add(TextSpan(text: rest.substring(0, at)));
    final style = marks[key]!;
    if (key == kEidDialCode) {
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: chipColor ?? colors.surface,
              borderRadius: AppRadius.rSm,
              boxShadow: chipColor == null ? AppShadows.of(context).l1 : null,
            ),
            child: Text(
              kEidDialCode,
              textDirection: TextDirection.ltr,
              style: style,
            ),
          ),
        ),
      );
    } else {
      spans.add(TextSpan(text: key, style: style));
    }
    rest = rest.substring(at + key.length);
  }
  return spans;
}

/// "جهازك الحالي": the navy card with this phone's name and, once it's
/// matched, its support badge. While the first check runs the badge is a
/// pulsing placeholder; an unmatched phone has no badge. `varies` has no
/// badge either (decided 2026-12-24): a small "ليش؟" link ([onWhy]) opens
/// the 09.3 sheet instead.
class CurrentDeviceCard extends StatelessWidget {
  const CurrentDeviceCard({
    super.key,
    required this.name,
    required this.status,
    this.checking = false,
    this.onTap,
    this.onWhy,
  });

  final String name;

  /// `null` before the first answer.
  final DeviceCheckStatus? status;
  final bool checking;

  /// Opens the matched device's sheet; `null` when there's none.
  final VoidCallback? onTap;

  /// "ليش؟" on a `varies` phone: opens the 09.3 sheet. `null` hides it.
  final VoidCallback? onWhy;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final badge = switch (status) {
      DeviceCheckStatus.supported => _Badge(
        icon: Symbols.check_circle,
        iconColor: colors.success,
        background: colors.successSurface,
        label: t.deviceCheckBadgeSupported,
      ),
      DeviceCheckStatus.unsupported => _Badge(
        icon: Symbols.error,
        iconColor: colors.warning,
        background: colors.warningSurface,
        label: t.deviceCheckBadgeUnsupported,
      ),
      DeviceCheckStatus.varies when onWhy != null => _WhyLink(onTap: onWhy!),
      _ when checking => Semantics(
        label: t.deviceCheckChecking,
        liveRegion: true,
        child: Pulse(
          child: Container(
            width: 84,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: AppRadius.rFull,
            ),
          ),
        ),
      ),
      _ => null,
    };

    final card = Container(
      key: const ValueKey('current-device-card'),
      decoration: BoxDecoration(
        borderRadius: AppRadius.rLg,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primaryDark, colors.primary, colors.textPrimary],
        ),
        boxShadow: AppShadows.of(context).l2,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.secondary.withValues(alpha: 0.2),
                borderRadius: AppRadius.rLg,
              ),
              child: Icon(
                Symbols.stay_current_portrait,
                size: 28,
                color: colors.secondaryFixed,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          t.deviceCheckCurrentDevice,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelMd.copyWith(
                            color: colors.secondaryFixed,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Static: Stitch's ping would run forever on
                      // this page (battery, and tests never settle).
                      Container(
                        key: const ValueKey('current-device-dot'),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: colors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    autoIsolate(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.headlineMd.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 12), badge],
          ],
        ),
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: AppRadius.rLg, onTap: onTap, child: card),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final Color background;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.rFull,
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, fill: 1, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.labelMd.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// "ليش؟" on the current-device card: 12/600 `secondaryFixed` with an
/// 18px `info`, a 48px target.
class _WhyLink extends StatelessWidget {
  const _WhyLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: t.deviceCheckWhy,
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('current-device-why'),
        onTap: onTap,
        borderRadius: AppRadius.rFull,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Symbols.info, size: 18, color: colors.secondaryFixed),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  t.deviceCheckWhy,
                  style: AppTextStyles.labelMd.copyWith(
                    color: colors.secondaryFixed,
                    decoration: TextDecoration.underline,
                    decorationColor: colors.secondaryFixed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "ما قدرنا نتأكد من جهازك": the neutral card when this phone matches no
/// device, with "دوّر على جهازك" and the `*#06#` tip.
class UnknownDeviceCard extends StatelessWidget {
  const UnknownDeviceCard({super.key, required this.onFind});

  final VoidCallback onFind;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final body = AppTextStyles.bodyMd.copyWith(
      color: colors.textBody,
      height: 22 / 14,
    );
    return Container(
      key: const ValueKey('unknown-device-card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.surfaceLow,
                  borderRadius: AppRadius.rMd,
                ),
                child: Icon(Symbols.help, size: 22, color: colors.textMuted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        t.deviceCheckUnknownTitle,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text.rich(
                      TextSpan(
                        children: markedSpans(
                          context,
                          t.deviceCheckUnknownBody(kEidDialCode),
                          {
                            kEidDialCode: body.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                              color: colors.textPrimary,
                            ),
                          },
                          chipColor: colors.surfaceLow,
                        ),
                      ),
                      style: body,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton.secondaryCompact(
              key: const ValueKey('find-my-phone'),
              label: t.deviceCheckFindMyPhone,
              leadingIcon: Symbols.search,
              onPressed: onFind,
            ),
          ),
        ],
      ),
    );
  }
}

/// One brand: its name, a count at the end, the rows in a white card, and
/// "عرض الكل" when only part of the brand shows.
class DeviceBrandGroup extends StatelessWidget {
  const DeviceBrandGroup({
    super.key,
    required this.title,
    required this.caption,
    required this.devices,
    required this.onTap,
    this.currentDeviceId,
    this.onShowAll,
  });

  final String title;
  final String caption;
  final List<CatalogDevice> devices;
  final ValueChanged<CatalogDevice> onTap;

  /// The row tagged "جهازك".
  final String? currentDeviceId;

  /// Shows "عرض الكل" when set.
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.headlineMd.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                caption,
                style: AppTextStyles.labelSm.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rLg,
            border: Border.all(color: colors.border),
            boxShadow: AppShadows.of(context).l1,
          ),
          child: Column(
            children: [
              for (final (i, device) in devices.indexed) ...[
                if (i > 0) Divider(height: 1, color: colors.surfaceLow),
                DeviceRow(
                  key: ValueKey('device-${device.id}'),
                  device: device,
                  current: device.id == currentDeviceId,
                  onTap: () => onTap(device),
                ),
              ],
            ],
          ),
        ),
        if (onShowAll != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: AppButton.text(
              key: ValueKey('show-all-$title'),
              label: t.deviceCheckShowAll,
              onPressed: onShowAll,
            ),
          ),
        ],
      ],
    );
  }
}

/// A 56px row: the phone icon, the Latin name (tagged "جهازك" for this
/// phone), a second line for `varies` and `unsupported`, and the support
/// icon at the end.
class DeviceRow extends StatelessWidget {
  const DeviceRow({
    super.key,
    required this.device,
    required this.onTap,
    this.current = false,
  });

  final CatalogDevice device;
  final VoidCallback onTap;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final (
      IconData icon,
      Color color,
      String? line,
      String status,
    ) = switch (device.esim) {
      DeviceEsim.supported => (
        Symbols.check_circle,
        colors.success,
        null,
        t.deviceCheckRowSupportedSemantics,
      ),
      DeviceEsim.unsupported => (
        Symbols.cancel,
        colors.warning,
        t.deviceCheckRowUnsupported,
        t.deviceCheckRowUnsupported,
      ),
      DeviceEsim.varies => (
        Symbols.error,
        colors.warning,
        t.deviceCheckRowVaries,
        t.deviceCheckRowVaries,
      ),
    };
    return Semantics(
      button: true,
      label: [
        device.name,
        if (current) t.deviceCheckYourDevice,
        status,
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  device.brandId == 'apple'
                      ? Symbols.phone_iphone
                      : Symbols.smartphone,
                  size: 18,
                  color: current ? colors.secondary : colors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              autoIsolate(device.name),
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelLg.copyWith(
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          if (current) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.secondaryFixed.withValues(
                                  alpha: 0.3,
                                ),
                                borderRadius: AppRadius.rSm,
                              ),
                              child: Text(
                                t.deviceCheckYourDevice,
                                style: AppTextStyles.labelSm.copyWith(
                                  color: colors.secondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (line != null)
                        Text(
                          line,
                          style: AppTextStyles.labelSm.copyWith(
                            color: colors.warningText,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(icon, size: 20, fill: 1, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "طريقة أكيدة للفحص": dial `*#06#`; an EID means the phone supports eSIM.
class EsimTipCard extends StatelessWidget {
  const EsimTipCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final body = AppTextStyles.bodyMd.copyWith(
      color: colors.textPrimary,
      height: 22 / 14,
    );
    return Container(
      key: const ValueKey('esim-tip-card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.successSurface.withValues(alpha: 0.8),
        borderRadius: AppRadius.rLg,
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: colors.secondary.withValues(alpha: 0.1),
              borderRadius: AppRadius.rMd,
            ),
            child: Icon(Symbols.info, size: 22, color: colors.secondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    t.deviceCheckTipTitle,
                    style: AppTextStyles.headlineMd.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text.rich(
                  TextSpan(
                    children: markedSpans(
                      context,
                      t.deviceCheckTipBody(kEidDialCode),
                      {
                        kEidDialCode: body.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                        'EID': body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.secondary,
                        ),
                      },
                    ),
                  ),
                  style: body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
