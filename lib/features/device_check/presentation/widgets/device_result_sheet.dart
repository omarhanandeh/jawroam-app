// The result sheets of the device check, by the device's `esim`:
// 09.1 supported (Stitch `16fb5b60`), 09.2 not supported (`17327286`) and
// 09.3 varies (`e0fd0bba`). Each has the round icon, the title and
// subtitle, a card of tips (with the device's note when it has one) and the
// actions. Supported: "تصفّح الباقات" (to the Store) and "فحص جهاز ثاني".
// The others: an outlined "فحص جهاز ثاني" and the WhatsApp link.
//
// For this phone the sheet follows the check (`GET /devices/check`), not the
// device's own `esim`: a model code can be a different version of a
// supported model (an S20 sold in the US answers `varies`). That sheet
// leaves out "open the app on that device": it's already open.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/bidi.dart';
import '../../../../core/utils/launchers.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/whatsapp_fab.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/device.dart';
import 'device_check_widgets.dart';

/// What the user chose in a result sheet.
enum DeviceSheetAction {
  /// "تصفّح الباقات" (09.1).
  browsePackages,

  /// "فحص جهاز ثاني".
  checkAnother,
}

/// Opens the sheet for [device]; returns the chosen action, or `null` when
/// it was dismissed. [esim] and [note] replace the device's own for this
/// phone's check, and [thisPhone] marks that sheet.
Future<DeviceSheetAction?> showDeviceResultSheet(
  BuildContext context, {
  required CatalogDevice device,
  DeviceEsim? esim,
  String? note,
  bool thisPhone = false,
  UriLauncher? launcher,
}) => showAppSheet<DeviceSheetAction>(
  context: context,
  showClose: false,
  child: DeviceResultSheet(
    device: device,
    esim: esim,
    note: note,
    thisPhone: thisPhone,
    launcher: launcher,
  ),
);

class DeviceResultSheet extends ConsumerWidget {
  const DeviceResultSheet({
    super.key,
    required this.device,
    this.esim,
    this.note,
    this.thisPhone = false,
    this.launcher,
  });

  final CatalogDevice device;

  /// The answer to show; the device's own `esim` when `null`.
  final DeviceEsim? esim;

  /// The caveat to show; the device's own note when `null`.
  final String? note;

  /// The sheet of this phone's check: no "open the app on that device" tip.
  final bool thisPhone;

  /// Opens WhatsApp; `url_launcher` when `null`. For tests.
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final name = autoIsolate(device.name);
    final whatsapp = supportWhatsAppUrl(ref);
    final text = AppTextStyles.bodyMd.copyWith(
      fontWeight: FontWeight.w500,
      color: colors.textPrimary,
      height: 22 / 14,
    );
    final note = this.note ?? device.note;
    final esim = this.esim ?? device.esim;

    final (
      IconData icon,
      Color fg,
      Color bg,
      String title,
      String subtitle,
    ) = switch (esim) {
      DeviceEsim.supported => (
        Symbols.check_circle,
        colors.success,
        colors.successSurface,
        t.deviceSheetSupportedTitle(name),
        t.deviceSheetSupportedSubtitle,
      ),
      DeviceEsim.unsupported => (
        Symbols.error,
        colors.warning,
        colors.warningSurface,
        t.deviceSheetUnsupportedTitle(name),
        t.deviceSheetUnsupportedSubtitle,
      ),
      DeviceEsim.varies => (
        Symbols.info,
        colors.warning,
        colors.warningSurface,
        t.deviceSheetVariesTitle(name),
        t.deviceSheetVariesSubtitle,
      ),
    };

    final dialTip = Text.rich(
      TextSpan(
        children: markedSpans(
          context,
          t.deviceSheetVariesTipDial(kEidDialCode),
          {kEidDialCode: text.copyWith(fontWeight: FontWeight.w700)},
        ),
      ),
      style: text,
    );

    final Widget tips = switch (esim) {
      DeviceEsim.supported => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.rXl,
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TipRow(
              icon: Symbols.check,
              iconColor: colors.secondary,
              iconBackground: colors.selectedTint,
              child: Text(t.deviceSheetSupportedTip, style: text),
            ),
            if (note != null) ...[
              const SizedBox(height: 14),
              _TipRow(
                icon: Symbols.info,
                iconColor: colors.secondary,
                iconBackground: colors.selectedTint,
                child: Text(note, style: text),
              ),
            ],
          ],
        ),
      ),
      DeviceEsim.unsupported => _InfoCard(
        children: [
          Text(t.deviceSheetUnsupportedTip, style: text),
          if (note != null) Text(note, style: text),
        ],
      ),
      DeviceEsim.varies => _InfoCard(
        children: [
          // One tip on this phone's sheet: no number.
          if (thisPhone)
            dialTip
          else
            _Numbered(number: 1, style: text, child: dialTip),
          if (!thisPhone)
            _Numbered(
              number: 2,
              style: text,
              child: Text(t.deviceSheetVariesTipApp, style: text),
            ),
          if (note != null) Text(note, style: text),
        ],
      ),
    };

    final checkAnother = t.deviceSheetCheckAnother;
    return Padding(
      key: ValueKey('device-sheet-${esim.wire}'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(icon, size: 40, fill: 1, color: fg),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineMd.copyWith(
                fontSize: 20,
                height: 28 / 20,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: AppSpacing.xl),
          tips,
          const SizedBox(height: AppSpacing.xl),
          if (esim == DeviceEsim.supported) ...[
            AppButton.primary(
              key: const ValueKey('sheet-browse-packages'),
              label: t.deviceSheetBrowsePackages,
              trailingIcon: Symbols.arrow_forward,
              mirrorIconsInRtl: true,
              expand: true,
              onPressed: () =>
                  Navigator.of(context).pop(DeviceSheetAction.browsePackages),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              key: const ValueKey('sheet-check-another'),
              label: checkAnother,
              onPressed: () =>
                  Navigator.of(context).pop(DeviceSheetAction.checkAnother),
            ),
          ] else ...[
            AppButton.secondary(
              key: const ValueKey('sheet-check-another'),
              expand: true,
              label: checkAnother,
              onPressed: () =>
                  Navigator.of(context).pop(DeviceSheetAction.checkAnother),
            ),
            if (whatsapp != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: TextButton.icon(
                  key: const ValueKey('sheet-whatsapp'),
                  onPressed: () => openSupportChat(
                    context,
                    url: whatsapp,
                    message: t.deviceCheckSupportMessage,
                    launcher: launcher,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.textMuted,
                    minimumSize: const Size(0, AppSpacing.minTouchTarget),
                  ),
                  icon: WhatsAppLogo(size: 18, color: colors.whatsapp),
                  label: Text(
                    t.whatsappFabLabel,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.child,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: iconBackground,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 16, color: iconColor),
      ),
      const SizedBox(width: 12),
      Expanded(child: child),
    ],
  );
}

/// The teal-tinted card of 09.2 and 09.3, with the info icon.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.1),
        borderRadius: AppRadius.rXl,
        border: Border.all(color: colors.secondary.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: colors.secondary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Symbols.info, size: 16, color: colors.secondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: 6),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A numbered tip: "1." in Western digits, then [child].
class _Numbered extends StatelessWidget {
  const _Numbered({
    required this.number,
    required this.style,
    required this.child,
  });

  final int number;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$number.', style: style),
      const SizedBox(width: 6),
      Expanded(child: child),
    ],
  );
}
