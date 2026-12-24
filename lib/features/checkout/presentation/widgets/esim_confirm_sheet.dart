// The sheet "ادفع الآن" opens while "جهازي بيدعم eSIM" is unticked
// (decided 2026-12-24). No Stitch frame: built from the app sheet and
// buttons, like the push sheet of 06.
//
// The title "تأكد إنه موبايلك بيدعم eSIM", one line, the 04a warning when this
// phone's check says unsupported, then "موبايلي بيدعم، كمّل الدفع" (ticks the
// box and pays) and the outlined "افحص موبايلي" (opens the device check).
// Closing the sheet does neither.

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/device_compat_row.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../device_check/domain/compat_state.dart';

/// What the customer chose in the sheet.
enum EsimConfirmChoice {
  /// "موبايلي بيدعم، كمّل الدفع".
  confirm,

  /// "افحص موبايلي".
  checkPhone,
}

/// Opens the sheet; returns the choice, or `null` when it was closed.
Future<EsimConfirmChoice?> showEsimConfirmSheet(
  BuildContext context, {
  required CompatState compat,
}) => showAppSheet<EsimConfirmChoice>(
  context: context,
  showClose: false,
  child: EsimConfirmSheet(compat: compat),
);

class EsimConfirmSheet extends StatelessWidget {
  const EsimConfirmSheet({super.key, required this.compat});

  /// This phone's check: unsupported adds the 04a warning.
  final CompatState compat;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Padding(
      key: const ValueKey('esim-confirm-sheet'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              t.checkoutEsimSheetTitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineMd.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            t.checkoutEsimSheetBody,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
          if (compat.status == CompatStatus.unsupported) ...[
            const SizedBox(height: AppSpacing.md),
            DeviceCompatRow(
              variant: CompatBannerVariant.unsupported,
              deviceName: compat.deviceName,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(
            key: const ValueKey('esim-sheet-confirm'),
            label: t.checkoutEsimSheetConfirm,
            expand: true,
            onPressed: () =>
                Navigator.of(context).pop(EsimConfirmChoice.confirm),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton.secondary(
            key: const ValueKey('esim-sheet-check'),
            label: t.checkoutEsimSheetCheck,
            expand: true,
            onPressed: () =>
                Navigator.of(context).pop(EsimConfirmChoice.checkPhone),
          ),
        ],
      ),
    );
  }
}
