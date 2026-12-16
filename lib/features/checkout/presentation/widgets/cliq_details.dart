// The CliQ details inside the CliQ card once the order exists (04b; Stitch
// `17667204`): the alias, the amount and the reference, each in a boxed
// `CopyRow`, the 3-step guide and the one-order-a-day note.
//
// The frame's countdown pill and "available for 30 minutes" line are left
// out: a CliQ order doesn't expire (API.md §6.3).

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/bidi.dart';
import '../../../../core/widgets/copy_row.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/order.dart';

class CliqDetailsView extends StatelessWidget {
  const CliqDetailsView({super.key, required this.cliq});

  final CliqDetails cliq;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final locale = Localizations.localeOf(context);
    final small = AppTextStyles.labelSm.copyWith(color: colors.textMuted);
    final steps = [
      t.cliqStepOpenBank,
      t.cliqStepTransfer(ltrIsolate(cliq.alias)),
      t.cliqStepComplete,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CopyRow(label: t.cliqAliasLabel, value: cliq.alias),
        const SizedBox(height: AppSpacing.sm),
        CopyRow(
          label: t.cliqAmountLabel,
          value: cliq.amount.format(locale, isolateNumber: true),
          // The bank app wants the number only.
          copyValue: cliq.amount.amount.toStringAsFixed(2),
          helper: t.cliqAmountHelper,
          ltr: false,
        ),
        const SizedBox(height: AppSpacing.sm),
        CopyRow(
          label: t.cliqReferenceLabel,
          value: cliq.paymentRef,
          helper: t.cliqReferenceHelper,
          helperIsWarning: true,
        ),
        const SizedBox(height: 12),
        Semantics(
          container: true,
          label: t.cliqGuideSemantics,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [
              for (final (i, step) in steps.indexed)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: AppSpacing.md,
                      child: Text('${i + 1}.', style: small),
                    ),
                    Expanded(child: Text(step, style: small)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Icon(Symbols.info, size: 14, color: colors.textMuted),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(t.cliqDailyNote, style: small)),
          ],
        ),
      ],
    );
  }
}
