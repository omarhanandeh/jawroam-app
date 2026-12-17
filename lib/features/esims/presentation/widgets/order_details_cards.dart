// Cards shared by the Order details layouts (11.1.1a/b/c), from Stitch
// `0039c240`:
// - [OrderStatusCard]: a tinted card (radius 12, 16px padding, no border)
//   with the status's filled icon and its 14/700 label, in the colours of
//   the status chip, and an optional 12/500 message under it.
// - [OrderPackageCard]: the white card with the 32px flag, the destination
//   name (18/700), the data and days chips, and the "data only" line.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/package_title.dart';
import '../../../../core/widgets/info_chip.dart';
import '../../../../core/widgets/order_card.dart' show OrderFlagAvatar;
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/domain/order.dart';
import '../../../checkout/presentation/widgets/checkout_sections.dart'
    show CheckoutCard;
import '../../../packages/domain/package.dart' show PackageType;

class OrderStatusCard extends StatelessWidget {
  const OrderStatusCard({super.key, required this.status, this.message});

  final OrderStatus status;

  /// A line under the label, such as the cancel reason.
  final String? message;

  static IconData iconFor(OrderStatus status) => switch (status) {
    OrderStatus.awaitingPayment => Symbols.schedule,
    OrderStatus.processing => Symbols.hourglass_top,
    OrderStatus.ready => Symbols.download_for_offline,
    OrderStatus.active => Symbols.check_circle,
    OrderStatus.expired => Symbols.history,
    OrderStatus.cancelled => Symbols.cancel,
    OrderStatus.failed => Symbols.error,
  };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final tone = StatusBadge.colorsFor(c, status);
    // Stitch draws the pending clock in the brighter amber.
    final iconColor = status == OrderStatus.awaitingPayment
        ? c.warning
        : tone.foreground;
    final message = this.message;

    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey('orderStatusCard'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: tone.background,
          borderRadius: AppRadius.rLg,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(iconFor(status), fill: 1, size: 24, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Centres the label on the 24px icon.
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      StatusBadge.labelFor(t, status),
                      style: AppTextStyles.labelLg.copyWith(
                        color: tone.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      message,
                      style: AppTextStyles.labelMd.copyWith(
                        color: tone.foreground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderPackageCard extends StatelessWidget {
  const OrderPackageCard({
    super.key,
    required this.order,
    this.trailing,
    this.body,
  });

  final Order order;

  /// At the end of the header row: 11.1.1c's status badge.
  final Widget? trailing;

  /// Under the header, in place of the "data only" line: 11.1.1c's usage.
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final package = order.package;
    final destination = package.destination;
    final data = PackageTitle.dataLabel(
      type: (package.type ?? PackageType.data).wire,
      dataGb: package.dataGb,
      dataMb: package.dataMb,
      locale: locale,
    );
    final days = package.days;

    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  label: package.title(locale),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      OrderFlagAvatar(destination: destination),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              destination?.name ?? package.name,
                              style: AppTextStyles.headlineMd.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (data != null || days != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: 6,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  if (data != null)
                                    InfoChip(
                                      label: data,
                                      ltr: !package.isUnlimited,
                                    ),
                                  if (days != null)
                                    InfoChip(label: t.packageDays(days)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
          body ??
              Text(
                t.checkoutDataOnly,
                style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
              ),
        ],
      ),
    );
  }
}
