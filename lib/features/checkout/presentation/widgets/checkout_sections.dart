// The blocks of checkout (04, 04a; Stitch `bdeb977e`, `16346156`): the
// order summary, the device row with "جهازي بيدعم eSIM", the read-only
// WhatsApp number, the CliQ card and the price summary.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/router.dart';
import '../../../../core/models/money.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/bidi.dart';
import '../../../../core/widgets/device_compat_row.dart';
import '../../../../core/widgets/flag_avatar.dart';
import '../../../../core/widgets/info_chip.dart';
import '../../../../core/widgets/phone_field.dart';
import '../../../../core/widgets/price_text.dart';
import '../../../../core/widgets/selectable_option_card.dart';
import '../../../../core/widgets/whatsapp_fab.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../device_check/domain/compat_state.dart';
import '../../../packages/domain/package.dart';
import '../../../store/domain/destination.dart';
import '../../domain/checkout_options.dart';
import '../../domain/order.dart';
import '../checkout_errors.dart';
import 'cliq_details.dart';

/// A white card with the L1 shadow: radius 12, 1px border, 16px padding.
class CheckoutCard extends StatelessWidget {
  const CheckoutCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: child,
    );
  }
}

/// A section heading: 18/700 `textPrimary`.
class CheckoutHeading extends StatelessWidget {
  const CheckoutHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTextStyles.headlineMd.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.of(context).textPrimary,
      ),
    ),
  );
}

/// The order summary (Stitch 04): the 32px flag and destination name with
/// the package price at the end; under them, 44px in, the data and days
/// chips, "data only", and "تغيير" (back to the package).
///
/// [destination] is the options' `destination` (or, from a server that
/// doesn't send it yet, the destination of `?slug=`); without it the API's
/// package name is shown instead.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({
    super.key,
    required this.package,
    required this.destination,
    required this.onChange,
  });

  final Package package;
  final CheckoutDestination? destination;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final destination = this.destination;
    final name = destination?.name ?? package.name;
    final data = package.dataLabel(locale);
    final heading = AppTextStyles.headlineMd.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );

    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: package.title(destination?.name, locale),
            excludeSemantics: true,
            child: Row(
              children: [
                FlagAvatar(
                  url: destination?.flagUrl,
                  icon: switch (destination?.type) {
                    DestinationType.country => null,
                    DestinationType.global => Symbols.language,
                    _ => Symbols.public,
                  },
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: heading)),
                const SizedBox(width: AppSpacing.sm),
                PriceText(package.price, style: heading),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: FlagSize.md + 12,
              top: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (data != null)
                      InfoChip(label: data, ltr: !package.isUnlimited),
                    InfoChip(label: t.packageDays(package.days)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  t.checkoutDataOnly,
                  style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: AppSpacing.xs),
                InkWell(
                  onTap: onChange,
                  borderRadius: AppRadius.rMd,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      child: Text(
                        t.checkoutChange,
                        style: AppTextStyles.labelLg.copyWith(
                          color: colors.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The [DeviceCompatRow] for [compatStateProvider], opening the device
/// check (09). Unsupported is a warning only: checkout isn't blocked.
class CheckoutDeviceRow extends ConsumerWidget {
  const CheckoutDeviceRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(compatStateProvider);
    return DeviceCompatRow(
      variant: switch (state.status) {
        CompatStatus.supported => CompatBannerVariant.supported,
        // Checkout asks as for an unknown phone (the box starts unticked).
        CompatStatus.varies ||
        CompatStatus.unknown => CompatBannerVariant.unknown,
        CompatStatus.unsupported => CompatBannerVariant.unsupported,
      },
      deviceName: state.deviceName,
      onCheck: () => context.push(AppRoutes.deviceCheck),
    );
  }
}

/// "جهازي بيدعم eSIM *" with a "شو يعني؟" link to the device check (09).
///
/// No frame has it; it follows the terms checkbox of 10.1 and the "save
/// card" box of 04: a 20px checkbox, a 14/500 label with the red required
/// star of the WhatsApp field, and a 14/600 `secondary` link like "تغيير".
/// The box and its label are one 48px toggle (one checkbox for screen
/// readers); the link is a 48px target of its own, and wraps under the
/// box when the text is large. [onChanged] `null`
/// disables the box, for example once the order exists.
class EsimConfirmCheckbox extends StatelessWidget {
  const EsimConfirmCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final onChanged = this.onChanged;
    final toggle = onChanged == null ? null : () => onChanged(!value);
    const minHeight = BoxConstraints(minHeight: AppSpacing.minTouchTarget);
    // The link moves under the box when both don't fit (large text).
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          checked: value,
          enabled: toggle != null,
          label: t.checkoutEsimConfirm,
          onTap: toggle,
          excludeSemantics: true,
          child: InkWell(
            onTap: toggle,
            excludeFromSemantics: true,
            borderRadius: AppRadius.rMd,
            child: ConstrainedBox(
              constraints: minHeight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 20,
                    child: Checkbox(
                      value: value,
                      onChanged: toggle == null ? null : (_) => toggle(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        text: t.checkoutEsimConfirm,
                        children: [
                          TextSpan(
                            text: ' *',
                            style: TextStyle(color: colors.error),
                          ),
                        ],
                      ),
                      style: AppTextStyles.bodyMd.copyWith(
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          link: true,
          child: InkWell(
            onTap: () => context.push(AppRoutes.deviceCheck),
            borderRadius: AppRadius.rMd,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    t.checkoutEsimConfirmWhat,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "وين نبعتلك الشريحة؟" and the read-only WhatsApp number (`contact.phone`)
/// with its helper. There's no email field (PLAN §1.1, 04).
class DeliverySection extends StatelessWidget {
  const DeliverySection({super.key, required this.phone});

  /// E.164.
  final String phone;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckoutHeading(t.checkoutDeliveryTitle),
        const SizedBox(height: 14),
        PhoneField(
          label: t.checkoutWhatsappLabel,
          value: phone,
          readOnly: true,
          helperText: t.checkoutWhatsappHelper,
          helperLeading: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: WhatsAppLogo(size: 16, color: colors.whatsapp),
          ),
        ),
      ],
    );
  }
}

/// The CliQ card: selected while it can be used, otherwise disabled with the
/// message for its `unavailable_reason`. It's never hidden (PLAN §0.1).
class CliqMethodCard extends StatelessWidget {
  const CliqMethodCard({
    super.key,
    required this.option,
    this.blockedReason,
    this.details,
  });

  final PaymentMethodOption option;

  /// Why `POST /orders` refused CliQ, which disables the card like an
  /// `unavailable_reason` would.
  final UnavailableReason? blockedReason;

  /// The order's CliQ details, shown expanded once it exists (04b).
  final CliqDetails? details;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final reason = blockedReason ?? option.unavailableReason;
    final available = option.available && blockedReason == null;
    final percent = option.paymentDiscountPercent;
    final details = this.details;
    return SelectableOptionCard(
      title: 'CliQ',
      titleDirection: TextDirection.ltr,
      subtitle: reason == null
          ? (details == null ? t.checkoutCliqSubtitle : null)
          : unavailableReasonMessage(t, reason),
      badge: available && percent > 0
          ? t.checkoutMethodDiscount(ltrIsolate(_percent(percent)))
          : null,
      selected: available,
      enabled: available,
      onTap: available ? () {} : null,
      body: details == null ? null : CliqDetailsView(cliq: details),
    );
  }

  static String _percent(num value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}

/// The price summary: "سعر الباقة" (`original`), then the package, coupon
/// and payment discounts, each only when above 0, a divider and the total.
/// The app shows the API's amounts and never computes them.
class PriceSummaryCard extends StatelessWidget {
  const PriceSummaryCard({super.key, required this.option});

  final PaymentMethodOption option;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    Widget line(String label, Money amount, {bool discount = false}) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        ),
        PriceText(
          amount,
          negative: discount,
          style: AppTextStyles.bodyMd.copyWith(
            fontWeight: FontWeight.w500,
            color: discount ? colors.successText : colors.textPrimary,
          ),
        ),
      ],
    );
    final total = AppTextStyles.headlineMd.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          line(t.checkoutPackagePrice, option.original),
          if (option.packageDiscount.isPositive)
            line(
              t.checkoutPackageDiscount,
              option.packageDiscount,
              discount: true,
            ),
          if (option.couponDiscount.isPositive)
            line(
              t.checkoutCouponDiscount,
              option.couponDiscount,
              discount: true,
            ),
          if (option.paymentDiscount.isPositive)
            line(
              t.checkoutPaymentDiscount,
              option.paymentDiscount,
              discount: true,
            ),
          Divider(height: 1, thickness: 1, color: colors.border),
          Row(
            children: [
              Expanded(child: Text(t.checkoutTotal, style: total)),
              PriceText(option.total, style: total),
            ],
          ),
        ],
      ),
    );
  }
}
