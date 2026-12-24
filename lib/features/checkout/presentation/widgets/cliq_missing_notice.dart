// An awaiting-payment CliQ order without its `cliq` block (the alias, the
// amount or the reference didn't come, for example when the CliQ number
// isn't set on the server): the customer can't know where to transfer, so
// 04b and 11.1.1a say so and point to WhatsApp, with the order number in
// the message, instead of showing a payment screen with nothing in it.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/launchers.dart' show UriLauncher;
import '../../../../core/widgets/whatsapp_support_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/order.dart';

/// Whether [order] waits for a CliQ transfer the app can't describe.
bool cliqDetailsMissing(Order order) =>
    order.status == OrderStatus.awaitingPayment &&
    order.paymentMethod == OrderPaymentMethod.cliq &&
    order.cliq == null;

class CliqMissingNotice extends StatelessWidget {
  const CliqMissingNotice({super.key, required this.order, this.launcher});

  final Order order;

  /// Opens WhatsApp; the app's launcher when `null`. For tests.
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.errorContainer.withValues(alpha: 0.35),
              borderRadius: AppRadius.rLg,
              border: Border.all(color: colors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.error, size: 24, color: colors.error),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        t.orderCliqMissingTitle,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        t.orderCliqMissingMessage,
                        style: AppTextStyles.bodyMd.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        WhatsAppSupportCard.compact(
          title: t.orderSupportTitle,
          subtitle: t.orderSupportSubtitle,
          message: t.orderCliqMissingSupportMessage(order.orderNumber),
          launcher: launcher,
        ),
      ],
    );
  }
}
