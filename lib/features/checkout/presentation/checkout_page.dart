// Checkout (04, 04a; Stitch `bdeb977e`, `16346156`).
//
// Top to bottom, 20px apart: the order summary with "تغيير", the device
// row (04a when the phone doesn't support eSIM: a warning, never a block,
// PLAN §0 #10), "وين نبعتلك الشريحة؟" with the read-only WhatsApp number,
// the payment methods, the promo code and the price summary. The
// sticky bar shows the total and "ادفع الآن".
//
// CliQ is the only method in the MVP; the card option isn't shown
// (`features.card_payment`, PLAN §0.1). An unavailable CliQ stays on screen,
// disabled, with its reason, and WhatsApp support under it. Once the order
// exists the CTA becomes "إكمال الطلب" and opens the CliQ details (06).
// Per-code order errors come with T-3.7; until then a failed "Pay now"
// shows the server's message in a toast.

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
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/sticky_cta_bar.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../packages/presentation/destination_packages_controller.dart';
import '../domain/checkout_options.dart';
import 'checkout_controller.dart';
import 'checkout_errors.dart';
import 'widgets/checkout_sections.dart';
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

    ref.listen(provider.select((s) => s.submitError), (_, error) {
      if (error == null) return;
      AppToast.show(context, payErrorMessage(t, error), icon: Symbols.error);
      ref.read(provider.notifier).clearError();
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
          options: options,
          method: method,
          destination: _destination(ref, options),
          phone: options.contactPhone ?? ref.watch(sessionProvider).user?.phone,
          promo: _promo(ref, state),
        );
        bar = _PayBar(request: request, state: state, method: method);
      }
    } else if (state.step == CheckoutStep.loadError) {
      body = _LoadError(
        error: state.loadError,
        onRetry: ref.read(provider.notifier).retry,
      );
    } else {
      body = const _CheckoutSkeleton();
    }

    return Scaffold(
      appBar: AppTopBar(title: t.checkoutTitle),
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

/// Back to the package: the page under checkout, or the store when
/// checkout was opened from a link.
void _backToPackage(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.store);
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({
    required this.options,
    required this.method,
    required this.destination,
    required this.phone,
    required this.promo,
  });

  final CheckoutOptions options;
  final PaymentMethodOption method;
  final CheckoutDestination? destination;
  final String? phone;

  /// The [PromoCodeRow].
  final Widget promo;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final phone = this.phone;
    final locale = Localizations.localeOf(context);
    const gap = SizedBox(height: CheckoutPage.blockGap);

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
          onChange: () => _backToPackage(context),
        ),
        gap,
        const CheckoutDeviceRow(),
        if (phone != null) ...[gap, DeliverySection(phone: phone)],
        gap,
        CheckoutHeading(t.checkoutPaymentTitle),
        const SizedBox(height: 12),
        CliqMethodCard(option: method),
        if (!options.hasAvailableMethod) ...[
          const SizedBox(height: 12),
          WhatsAppSupportCard.compact(
            title: t.checkoutNoMethodSubtitle,
            message: t.checkoutNoMethodMessage(
              options.package.title(destination?.name, locale),
            ),
          ),
        ],
        gap,
        promo,
        gap,
        PriceSummaryCard(option: method),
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
  const _LoadError({required this.error, required this.onRetry});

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
          onPressed: () => _backToPackage(context),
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
    if (order != null) {
      cta = AppButton.primary(
        label: t.checkoutCompleteOrder,
        trailingIcon: Symbols.arrow_forward,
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
        onPressed: state.canPay
            ? () => ref.read(checkoutControllerProvider(request).notifier).pay()
            : null,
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
