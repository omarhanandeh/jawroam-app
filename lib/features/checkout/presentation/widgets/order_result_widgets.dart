// Blocks shared by the order result pages 06 (pending) and 06a (success),
// from Stitch `11114167` and `fee2d019`:
// - [WhatsAppPhoneChip]: the white pill under the subtitle with the green
//   WhatsApp mark and the user's phone (LTR), where the eSIM is sent.
// - [ResultOrderCard]: the order card. The 32px flag (1px border) and the
//   destination name with the price at the end (both 18/600), the data and
//   days chips, then a divider and a footer: on 06 the order number and the
//   status chip.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/phone.dart';
import '../../../../core/widgets/flag_avatar.dart';
import '../../../../core/widgets/info_chip.dart';
import '../../../../core/widgets/price_text.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/whatsapp_fab.dart' show WhatsAppLogo;
import '../../../../core/utils/package_title.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../packages/domain/package.dart' show PackageType;
import '../../../store/domain/destination.dart';
import '../../domain/order.dart';
import 'checkout_sections.dart' show CheckoutCard;

/// The user's WhatsApp number in a pill, for example "+962 79 123 4567".
class WhatsAppPhoneChip extends StatelessWidget {
  const WhatsAppPhoneChip({super.key, required this.phone});

  /// E.164, from the signed-in user.
  final String phone;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final number = '+${JordanPhone.callingCode} ${JordanPhone.format(phone)}';
    return Semantics(
      container: true,
      label: t.orderWhatsAppChipSemantics(number),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border),
          borderRadius: AppRadius.rFull,
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WhatsAppLogo(size: 16, color: colors.whatsapp),
              const SizedBox(width: 6),
              Text(
                number,
                style: AppTextStyles.labelMd.copyWith(
                  color: colors.textPrimary,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The order card of 06 / 06a.
class ResultOrderCard extends StatelessWidget {
  /// 06: the order number and the status chip, with "بانتظار التأكيد"
  /// (awaiting confirmation) while the order is `awaiting_payment`.
  const ResultOrderCard.pending({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final package = order.package;
    final destination = package.destination;
    final heading = AppTextStyles.headlineMd.copyWith(
      color: colors.textPrimary,
    );
    final data = PackageTitle.dataLabel(
      type: (package.type ?? PackageType.data).wire,
      dataGb: package.dataGb,
      dataMb: package.dataMb,
      locale: locale,
    );
    final days = package.days;
    final price = order.price;

    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: package.title(locale),
            excludeSemantics: true,
            child: Row(
              children: [
                FlagAvatar(
                  url: destination?.flagUrl,
                  code: destination?.type == DestinationType.country
                      ? destination?.code
                      : null,
                  icon: switch (destination?.type) {
                    DestinationType.country => null,
                    DestinationType.global => Symbols.language,
                    _ => Symbols.public,
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    destination?.name ?? package.name,
                    style: heading,
                  ),
                ),
                if (price != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  PriceText(price, style: heading),
                ],
              ],
            ),
          ),
          if (data != null || days != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                if (data != null)
                  InfoChip(label: data, ltr: !package.isUnlimited),
                if (days != null) InfoChip(label: t.packageDays(days)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Container(height: 1, color: colors.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    label: t.orderNumberSemantics(order.orderNumber),
                    excludeSemantics: true,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '#${order.orderNumber}',
                        style: AppTextStyles.labelMd.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(
                status: order.status,
                label: order.status == OrderStatus.awaitingPayment
                    ? t.orderAwaitingConfirmation
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
