// Order details for an activated eSIM (11.1.1c, Stitch `a1d83566`; TASKS
// T-4.6), and the same layout greyed out for an expired one:
// - the package card with the "نشطة" badge (pulsing dot) at the end, then
//   the usage from `esim.usage` ([UsageBar]), the days left from
//   `esim.expires_at` and "last updated";
// - the install card in its installed state, with the reinstall warning;
// - the shared payment card, with the discount lines (11.1.1c shows the
//   coupon chip);
// - the WhatsApp row, with the order number in the message.
//
// Unlimited eSIMs (API.md §2.4, decided 2026-12-17): `usage` covers the
// whole plan and `usage.daily` is `null` for now, so they show "X used in
// total" with no bar, and the package's daily cap as text, worded like the
// package card ("1 GB بسرعة عالية يومياً، بعدها 512 Kbps"). `usage.daily`
// is parsed but not shown yet.
//
// Expired: the "منتهية" badge, the package card in grey with "the plan
// ended on …" instead of the days left, and no install card (nothing to
// install any more).
//
// Under the usage, the package card ends with one full-width button, styled
// like 11.1.1c's "شحن الباقة" (48px primary, `add_circle`):
// - `esim.can_top_up` true: "اشحن الشريحة". Top-up is done on WhatsApp in
//   v1 (API.md §2.4, §9): it opens WhatsApp (`support.whatsapp_url`) with a
//   message in the app language naming the destination, the plan and the
//   order number; the team tops the eSIM up from the agent portal.
// - Otherwise (and always when expired): "اشتري باقة جديدة", which opens the
//   destination's packages (02 / 03). Hidden when the order has no
//   destination slug. Without a WhatsApp URL a top-uppable eSIM gets this
//   one too.
//
// No "تحميل الفاتورة" (invoice): Post-MVP. Pull to refresh (the page's)
// reads the order, and so the usage, again.

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/router.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/package_title.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/launchers.dart' show UriLauncher;
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/install_card.dart';
import '../../../../core/widgets/package_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/usage_bar.dart';
import '../../../../core/widgets/whatsapp_fab.dart';
import '../../../../core/widgets/whatsapp_support_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/domain/order.dart';
import '../../../packages/domain/package.dart';
import 'order_details_cards.dart';
import 'order_payment_card.dart';

class ActiveSection extends ConsumerWidget {
  const ActiveSection({
    super.key,
    required this.order,
    this.now,
    this.platform,
    this.launcher,
    this.share = defaultShareLauncher,
  });

  /// The order (`status = active` or `expired`).
  final Order order;

  /// The clock for the days left and "last updated"; `clock.now()` when
  /// `null`.
  final DateTime? now;

  /// For the install card's quick-install link; the theme's by default.
  final TargetPlatform? platform;

  /// Opens quick install and WhatsApp; `url_launcher` when `null`. For
  /// tests.
  final UriLauncher? launcher;

  /// Opens the share sheet ("حفظ الصورة", the install link). For tests.
  final ShareLauncher share;

  /// How long the install card may say "being prepared" for an eSIM that
  /// is already active before it says to contact us: nothing reads the
  /// order again here, so it would never change on its own.
  static const Duration installTimeout = Duration(seconds: 10);

  bool get _expired => order.status == OrderStatus.expired;

  /// The grey of an expired eSIM: the colours drained, as on 11.1.1c's
  /// expired variant.
  static const ColorFilter _greyscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.7, 0,
  ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final phone = ref.watch(sessionProvider.select((s) => s.user?.phone));
    final esim = order.esim;
    final install = esim?.install ?? EsimInstall.fromJson(null);
    final supportUrl = supportWhatsAppUrl(ref);

    final usage = _UsageBlock(order: order, now: now ?? clock.now());
    final packageCard = OrderPackageCard(
      order: order,
      trailing: StatusBadge(status: order.status),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (_expired)
            ColorFiltered(colorFilter: _greyscale, child: usage)
          else
            usage,
          _PlanAction(order: order, launcher: launcher),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gutter,
      children: [
        packageCard,
        if (!_expired)
          InstallCard(
            key: const ValueKey('activeInstallCard'),
            install: install,
            look: InstallCardLook.installed,
            whatsappPhone: phone,
            onInstallSteps: () =>
                context.push(AppRoutes.installStepsLocation()),
            platform: platform,
            launcher: launcher,
            share: share,
            preparingTimeout: installTimeout,
            onContactSupport: supportUrl == null
                ? null
                : () => openSupportChat(
                    context,
                    url: supportUrl,
                    message: t.installLateSupportMessage(order.orderNumber),
                    launcher: launcher,
                  ),
          ),
        OrderPaymentCard(order: order),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: WhatsAppSupportCard.compact(
            title: t.orderSupportTitle,
            subtitle: t.orderSupportSubtitle,
            message: t.orderSupportMessage(order.orderNumber),
            launcher: launcher,
          ),
        ),
      ],
    );
  }
}

/// "اشحن الشريحة" (on WhatsApp) when the eSIM can be topped up, otherwise
/// "اشتري باقة جديدة" (the destination's packages).
class _PlanAction extends ConsumerWidget {
  const _PlanAction({required this.order, this.launcher});

  final Order order;
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final whatsapp = supportWhatsAppUrl(ref);
    final topUp =
        whatsapp != null &&
        order.status != OrderStatus.expired &&
        (order.esim?.canTopUp ?? false);

    if (topUp) {
      return AppButton.primary(
        key: const ValueKey('orderTopUp'),
        label: t.orderTopUp,
        leadingIcon: Symbols.add_circle,
        expand: true,
        onPressed: () => openSupportChat(
          context,
          url: whatsapp,
          message: topUpMessage(order, t, Localizations.localeOf(context)),
          launcher: launcher,
        ),
      );
    }

    final destination = order.package.destination;
    final slug = destination?.slug;
    if (destination == null || slug == null) return const SizedBox.shrink();
    return AppButton.primary(
      key: const ValueKey('orderBuyNewPlan'),
      label: t.orderBuyNewPlan,
      leadingIcon: Symbols.add_shopping_cart,
      expand: true,
      onPressed: () =>
          context.push(AppRoutes.destination(destination.type, slug)),
    );
  }
}

/// The prefilled WhatsApp message of "اشحن الشريحة": "مرحبا، بدي أشحن شريحة
/// تركيا، باقة 5 GB • 30 يوم، رقم الطلب JW-…".
@visibleForTesting
String topUpMessage(Order order, AppLocalizations t, Locale locale) {
  final package = order.package;
  final data = PackageTitle.dataLabel(
    type: (package.type ?? PackageType.data).wire,
    dataGb: package.dataGb,
    dataMb: package.dataMb,
    locale: locale,
  );
  final days = package.days == null
      ? null
      : PackageTitle.daysLabel(package.days!, locale);
  final plan = PackageTitle.joinParts(data: data, days: days);
  return t.orderTopUpMessage(
    package.destination?.name ?? package.name,
    plan.isEmpty ? package.name : plan,
    order.orderNumber,
  );
}

/// The usage bar, then the days left (or when the plan ended), then "last
/// updated".
class _UsageBlock extends StatelessWidget {
  const _UsageBlock({required this.order, required this.now});

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final usage = order.esim?.usage;
    final expiresAt = order.esim?.expiresAt;
    final expired = order.status == OrderStatus.expired;

    final cap = order.package.isUnlimited ? order.package.dailyCap : null;
    final capText = cap == null ? null : PackageCard.capText(cap, t, locale);

    final String? validity;
    final IconData icon;
    if (expired) {
      icon = Symbols.event_busy;
      validity = expiresAt == null
          ? formatDaysLeft(DateTime(0), locale)
          : t.orderExpiredOn(formatDate(expiresAt, locale));
    } else {
      icon = Symbols.schedule;
      validity = expiresAt == null
          ? null
          : formatDaysLeft(expiresAt, locale, now: now);
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: UsageBar(
        usage: usage,
        now: now,
        capText: capText,
        beforeUpdated: [
          if (validity != null)
            Row(
              key: const ValueKey('orderValidity'),
              children: [
                Icon(icon, size: 16, color: colors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    validity,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
