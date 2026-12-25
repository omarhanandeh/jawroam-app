// Checkout (04, 04a, 04b; Stitch `bdeb977e`, `16346156`, `17667204`).
//
// The top bar always has the back button, as on the other pushed pages:
// checkout opened after login or from a link has nothing to pop, and then
// it goes to the package page.
//
// Top to bottom, 20px apart: the order summary with "تغيير", the device
// row (04a when the phone doesn't support eSIM: a warning, never a block,
// PLAN §0 #10) with the required "جهازي بيدعم eSIM" box under it (ticked
// only when the check says supported, esim_confirmation.dart; "ادفع الآن"
// stays enabled, and while the box is unticked it opens the sheet of
// esim_confirm_sheet.dart instead of paying), "وين نبعتلك الشريحة؟" with the
// read-only WhatsApp number,
// the payment methods, the promo code and the price summary. The sticky
// bar shows the total and "ادفع الآن".
//
// CliQ is the only method in the MVP; the card option isn't shown
// (`features.card_payment`, PLAN §0.1). An unavailable CliQ stays on screen,
// disabled, with its reason, and WhatsApp support under it.
//
// Once the order exists (04b), the CliQ card expands with the alias, amount
// and reference and the 3-step guide, and the CTA becomes "إتمام الطلب",
// which opens 06 (an order that came without its CliQ details shows
// cliq_missing_notice.dart and "متابعة الطلب" instead). A failed "Pay now" (API.md §6.2) either disables the
// CliQ card with its reason (the CliQ refusals and the daily limit;
// with the daily limit and an open order, open_order_card.dart offers to
// open it), or shows an error card under it: retry, "Back to store", "Back to
// package", or the server's message with retry and WhatsApp.
//
// A repeated purchase can return an order that has moved on (200, API.md
// §6.2): it opens the screen of its status, never the transfer details.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/sticky_cta_bar.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../packages/presentation/destination_packages_controller.dart';
import '../domain/checkout_options.dart';
import '../../device_check/domain/compat_state.dart';
import '../domain/order.dart';
import 'checkout_controller.dart';
import 'checkout_errors.dart';
import 'esim_confirmation.dart';
import 'order_polling_controller.dart' show OrderPollOutcome;
import 'widgets/checkout_sections.dart';
import 'widgets/cliq_missing_notice.dart';
import 'widgets/esim_confirm_sheet.dart';
import 'widgets/open_order_card.dart';
import 'widgets/promo_code_row.dart';

class CheckoutPage extends ConsumerWidget {
  const CheckoutPage({super.key, required this.request});

  final CheckoutRequest request;

  /// The space between blocks.
  static const double blockGap = AppSpacing.lg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final provider = checkoutControllerProvider(request);
    final state = ref.watch(provider);
    final failure = state.payFailure;
    ref.listen(provider.select((s) => s.order), (_, order) {
      if (order == null || order.status == OrderStatus.awaitingPayment) return;
      // Something is open over checkout: the CTA opens the order later.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      context.pushReplacement(switch (OrderPollOutcome.of(order.status)) {
        OrderPollOutcome.waiting => AppRoutes.checkoutPending(order.id),
        OrderPollOutcome.confirmed => AppRoutes.checkoutSuccess(order.id),
        OrderPollOutcome.failed => AppRoutes.checkoutFailed(order.id),
      }, extra: order);
    });

    final options = state.options;
    final Widget body;
    Widget? bar;
    if (options != null) {
      final method = state.method;
      if (method == null) {
        body = _NoMethod(
          options: options,
          destination: _destination(ref, options),
        );
      } else {
        body = _Loaded(
          request: request,
          options: options,
          method: method,
          destination: _destination(ref, options),
          phone: options.contactPhone ?? ref.watch(sessionProvider).user?.phone,
          promo: _promo(ref, state),
          esim: EsimConfirmCheckbox(
            value: ref.watch(esimConfirmedProvider(request)),
            onChanged: state.step == CheckoutStep.options
                ? ref.read(esimConfirmationProvider(request).notifier).set
                : null,
          ),
          details: state.order?.status == OrderStatus.awaitingPayment
              ? state.order!.cliq
              : null,
          couponRefused: state.couponReason != null,
          cliqMissing: state.order != null && cliqDetailsMissing(state.order!)
              ? state.order
              : null,
          openOrder: state.order == null ? state.openOrder : null,
          blockedReason: failure?.kind == PayFailureKind.blocked
              ? failure!.reason
              : null,
          failure: failure == null || failure.kind == PayFailureKind.blocked
              ? null
              : _PayFailureCard(
                  request: request,
                  failure: failure,
                  // As "ادفع الآن": asks about the eSIM box when it was
                  // unticked after the failure.
                  onRetry: () => _pay(context, ref, request),
                ),
        );
        bar = _PayBar(request: request, state: state, method: method);
      }
    } else if (state.step == CheckoutStep.loadError) {
      body = _LoadError(
        request: request,
        error: state.loadError,
        onRetry: ref.read(provider.notifier).retry,
      );
    } else {
      body = const _CheckoutSkeleton();
    }

    return Scaffold(
      appBar: AppTopBar(
        title: t.checkoutTitle,
        showBack: true,
        onBack: () => _backToPackage(context, request),
      ),
      bottomNavigationBar: bar,
      body: body,
    );
  }

  /// The promo-code row for [state].
  Widget _promo(WidgetRef ref, CheckoutState state) {
    final notifier = ref.read(checkoutControllerProvider(request).notifier);
    return PromoCodeRow(
      appliedCode: state.appliedCoupon,
      reducedByFloor: state.method?.coupon?.reducedByFloor ?? false,
      reason: state.couponReason,
      error: state.couponError,
      busy: state.couponBusy,
      enabled: state.canEditCoupon,
      onApply: notifier.applyCoupon,
      onRemove: notifier.removeCoupon,
    );
  }

  /// The options' `destination`. A server that doesn't send it yet falls
  /// back to the destination of `?slug=`, once it's loaded.
  CheckoutDestination? _destination(WidgetRef ref, CheckoutOptions options) {
    final fromOptions = options.destination;
    if (fromOptions != null) return fromOptions;
    final slug = request.slug;
    if (slug == null) return null;
    final d = ref.watch(destinationDetailsProvider(slug)).value?.destination;
    if (d == null) return null;
    return CheckoutDestination(
      slug: d.slug,
      type: d.type,
      name: d.name,
      nameAlt: d.nameAlt,
      flagUrl: d.flagUrl,
    );
  }
}

/// Back to the package: the page under checkout. When there's none (opened
/// after login or from a link), the destination page of `?slug=` with the
/// package selected, or the store without a slug.
void _backToPackage(BuildContext context, CheckoutRequest request) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  final slug = request.slug;
  context.go(
    slug == null
        ? AppRoutes.store
        : AppRoutes.destinationLinkLocation(slug, packageId: request.packageId),
  );
}

class _Loaded extends StatefulWidget {
  const _Loaded({
    required this.request,
    required this.options,
    required this.method,
    required this.destination,
    required this.phone,
    required this.promo,
    required this.esim,
    this.couponRefused = false,
    this.details,
    this.cliqMissing,
    this.openOrder,
    this.blockedReason,
    this.failure,
  });

  final CheckoutRequest request;
  final CheckoutOptions options;
  final PaymentMethodOption method;
  final CheckoutDestination? destination;
  final String? phone;

  /// The [PromoCodeRow].
  final Widget promo;

  /// The promo code wasn't used; its reason is in [promo].
  final bool couponRefused;

  /// The [EsimConfirmCheckbox].
  final Widget esim;

  /// The order's CliQ details, once it exists (04b).
  final CliqDetails? details;

  /// The created order, when it came without its CliQ details.
  final Order? cliqMissing;

  /// Today's open CliQ order, when the daily limit blocks CliQ.
  final OpenOrderRef? openOrder;

  /// Why `POST /orders` refused CliQ.
  final UnavailableReason? blockedReason;

  /// The [_PayFailureCard] after any other failed "Pay now".
  final Widget? failure;

  @override
  State<_Loaded> createState() => _LoadedState();
}

class _LoadedState extends State<_Loaded> {
  final _cliqKey = GlobalKey();
  final _failureKey = GlobalKey();
  final _promoKey = GlobalKey();

  @override
  void didUpdateWidget(_Loaded old) {
    super.didUpdateWidget(old);
    // Bring the CliQ details, the error, or the reason "Pay now" dropped the
    // promo code into view when they appear.
    final key = old.details == null && widget.details != null
        ? _cliqKey
        : old.failure == null && widget.failure != null
        ? _failureKey
        : !old.couponRefused && widget.couponRefused
        ? _promoKey
        : null;
    if (key == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = key.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final options = widget.options;
    final destination = widget.destination;
    final phone = widget.phone;
    final failure = widget.failure;
    final request = widget.request;
    final locale = Localizations.localeOf(context);
    const gap = SizedBox(height: CheckoutPage.blockGap);
    final blocked = !options.hasAvailableMethod || widget.blockedReason != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.md,
        AppSpacing.screenMargin,
        AppSpacing.xl,
      ),
      children: [
        OrderSummaryCard(
          package: options.package,
          destination: destination,
          onChange: () => _backToPackage(context, request),
        ),
        gap,
        const CheckoutDeviceRow(),
        const SizedBox(height: AppSpacing.xs),
        widget.esim,
        if (phone != null) ...[gap, DeliverySection(phone: phone)],
        gap,
        CheckoutHeading(t.checkoutPaymentTitle),
        const SizedBox(height: 12),
        CliqMethodCard(
          key: _cliqKey,
          option: widget.method,
          blockedReason: widget.blockedReason,
          details: widget.details,
        ),
        if (widget.cliqMissing != null) ...[
          const SizedBox(height: 12),
          CliqMissingNotice(order: widget.cliqMissing!),
        ],
        if (blocked && widget.openOrder != null) ...[
          const SizedBox(height: 12),
          OpenOrderCard(order: widget.openOrder!),
        ],
        if (blocked) ...[
          const SizedBox(height: 12),
          WhatsAppSupportCard.compact(
            title: t.checkoutNoMethodSubtitle,
            message: t.checkoutNoMethodMessage(
              options.package.title(destination?.name, locale),
            ),
          ),
        ],
        if (failure != null) ...[
          const SizedBox(height: 12),
          KeyedSubtree(key: _failureKey, child: failure),
        ],
        gap,
        KeyedSubtree(key: _promoKey, child: widget.promo),
        gap,
        PriceSummaryCard(option: widget.method),
      ],
    );
  }
}

/// What a failed "Pay now" says, with what the customer can do next: try
/// again, go back to the store or the package, or message support.
class _PayFailureCard extends StatelessWidget {
  const _PayFailureCard({
    required this.request,
    required this.failure,
    required this.onRetry,
  });

  final CheckoutRequest request;
  final PayFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final kind = failure.kind;
    final Widget? action = switch (kind) {
      PayFailureKind.tryLater ||
      PayFailureKind.offline ||
      PayFailureKind.unknown => AppButton.secondary(
        label: t.actionRetry,
        leadingIcon: Symbols.refresh,
        expand: true,
        onPressed: onRetry,
      ),
      PayFailureKind.packageGone => AppButton.primary(
        label: t.checkoutBackToStore,
        expand: true,
        onPressed: () => context.go(AppRoutes.store),
      ),
      PayFailureKind.badRequest => AppButton.primary(
        label: t.checkoutBackToPackage,
        expand: true,
        onPressed: () => _backToPackage(context, request),
      ),
      PayFailureKind.blocked => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.errorContainer.withValues(alpha: 0.35),
              borderRadius: AppRadius.rLg,
              border: Border.all(color: colors.error.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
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
                            t.payErrorTitle,
                            style: AppTextStyles.labelLg.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            payFailureMessage(t, failure),
                            style: AppTextStyles.bodyMd.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                ?action,
              ],
            ),
          ),
        ),
        if (kind == PayFailureKind.unknown)
          WhatsAppSupportCard.compact(
            title: t.checkoutNoMethodSubtitle,
            message: t.payErrorSupportMessage,
          ),
      ],
    );
  }
}

/// No payment method came back at all: the purchase goes through WhatsApp.
class _NoMethod extends StatelessWidget {
  const _NoMethod({required this.options, required this.destination});

  final CheckoutOptions options;
  final CheckoutDestination? destination;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      child: Column(
        children: [
          EmptyState(
            icon: Symbols.credit_card_off,
            title: t.checkoutNoMethodTitle,
            subtitle: t.checkoutNoMethodSubtitle,
          ),
          WhatsAppSupportCard(
            message: t.checkoutNoMethodMessage(
              options.package.title(destination?.name, locale),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.request,
    required this.error,
    required this.onRetry,
  });

  final CheckoutRequest request;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final Widget child = switch (loadFailureFor(error)) {
      CheckoutLoadFailure.packageGone => EmptyState(
        icon: Symbols.sim_card,
        title: t.checkoutPackageGoneTitle,
        subtitle: t.checkoutPackageGoneSubtitle,
        action: AppButton.primary(
          label: t.checkoutBackToStore,
          onPressed: () => context.go(AppRoutes.store),
        ),
      ),
      CheckoutLoadFailure.badRequest => EmptyState(
        icon: Symbols.error,
        title: t.checkoutBadRequestTitle,
        subtitle: t.checkoutBadRequestSubtitle,
        action: AppButton.primary(
          label: t.checkoutBackToPackage,
          onPressed: () => _backToPackage(context, request),
        ),
      ),
      CheckoutLoadFailure.retryable => ErrorView(
        error: error,
        onRetry: onRetry,
      ),
    };
    return SingleChildScrollView(child: child);
  }
}

/// The checkouts whose sheet of [_pay] is on screen, by their controller
/// (one checkout, one sheet).
final _esimSheetOpen = Expando<bool>();

/// "ادفع الآن": pays when "جهازي بيدعم eSIM" is ticked; otherwise asks in
/// the sheet first. "موبايلي بيدعم، كمّل الدفع" ticks the box and pays, "افحص
/// موبايلي" opens the device check (a check that comes back supported ticks
/// the box, as the customer hasn't answered). The failure card's retry runs
/// it too.
Future<void> _pay(
  BuildContext context,
  WidgetRef ref,
  CheckoutRequest request,
) async {
  final controller = ref.read(checkoutControllerProvider(request).notifier);
  if (ref.read(esimConfirmedProvider(request))) {
    await controller.pay();
    return;
  }
  // A second tap while the sheet is opening must not stack another one.
  if (_esimSheetOpen[controller] ?? false) return;
  _esimSheetOpen[controller] = true;
  final EsimConfirmChoice? choice;
  try {
    choice = await showEsimConfirmSheet(
      context,
      compat: ref.read(compatStateProvider),
    );
  } finally {
    _esimSheetOpen[controller] = false;
  }
  if (!context.mounted) return;
  switch (choice) {
    case EsimConfirmChoice.confirm:
      ref.read(esimConfirmationProvider(request).notifier).set(true);
      await controller.pay();
    case EsimConfirmChoice.checkPhone:
      unawaited(context.push(AppRoutes.deviceCheck));
    case null:
      break;
  }
}

class _PayBar extends ConsumerWidget {
  const _PayBar({
    required this.request,
    required this.state,
    required this.method,
  });

  final CheckoutRequest request;
  final CheckoutState state;
  final PaymentMethodOption method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final order = state.order;

    final AppButton cta;
    if (order != null &&
        (order.status != OrderStatus.awaitingPayment ||
            cliqDetailsMissing(order))) {
      // No transfer to confirm: the order page, not "order received".
      cta = AppButton.primary(
        label: t.orderTrack,
        expand: true,
        onPressed: () => context.go(AppRoutes.esimDetails(order.id)),
      );
    } else if (order != null) {
      cta = AppButton.primary(
        label: t.checkoutCompleteOrder,
        leadingIcon: Symbols.check,
        expand: true,
        onPressed: () =>
            context.pushReplacement(AppRoutes.checkoutPending(order.id)),
      );
    } else {
      cta = AppButton.primary(
        label: t.checkoutPayNow,
        // The symbol mirrors itself: it points left in Arabic.
        trailingIcon: Symbols.arrow_forward,
        expand: true,
        loading: state.step == CheckoutStep.submitting,
        loadingLabel: t.checkoutPaying,
        onPressed: state.canPay ? () => _pay(context, ref, request) : null,
      );
    }

    return StickyCtaBar(
      total: method.total,
      cta: cta,
      footnote: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Symbols.account_balance, size: 14, color: colors.textMuted),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              t.checkoutCliqFootnote,
              style: AppTextStyles.labelSm.copyWith(color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutSkeleton extends StatelessWidget {
  const _CheckoutSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(AppSpacing.screenMargin),
    children: const [
      SkeletonCard(),
      SizedBox(height: CheckoutPage.blockGap),
      Skeleton(height: 48, borderRadius: AppRadius.rLg),
      SizedBox(height: CheckoutPage.blockGap),
      Skeleton(width: 180, height: 20),
      SizedBox(height: 14),
      Skeleton(height: 56, borderRadius: AppRadius.rLg),
      SizedBox(height: CheckoutPage.blockGap),
      Skeleton(width: 140, height: 20),
      SizedBox(height: 14),
      Skeleton(height: 72, borderRadius: AppRadius.rLg),
      SizedBox(height: CheckoutPage.blockGap),
      SkeletonCard(),
    ],
  );
}
