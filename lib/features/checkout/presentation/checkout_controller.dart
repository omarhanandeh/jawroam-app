// State of checkout (04, 04a, 04b): `GET /checkout/options` and
// `POST /orders` (API.md §6.1, §6.2).
//
// A small state machine:
//
//   loading ──► options ──► submitting ──► ordered (CliQ details, 04b)
//      │  ▲        ▲            │
//      ▼  │        └────────────┘ (the order failed: back to options with
//   loadError (retry)              the error)
//
// "Pay now" works only on `options` with CliQ available and no promo-code
// request in flight. The per-code order errors (T-3.7) build on this.
//
// Promo code (T-3.6): "Apply" and "Remove" reload the options with or
// without `coupon_code` while the page stays on `options` ([couponBusy]).
// `POST /orders` sends the code only when the last options had it applied.
// A 422 `coupon_*` from `POST /orders` shows its reason under the field,
// drops the code and reloads the options; the customer taps "Pay now" again.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/json_read.dart';
import '../../../core/network/api_exception.dart';
import '../data/checkout_repository.dart';
import '../domain/checkout_options.dart';
import '../domain/order.dart';

/// What `/checkout?package_id=&days=&slug=` asks for.
@immutable
class CheckoutRequest {
  const CheckoutRequest({required this.packageId, this.days, this.slug});

  /// The request in [uri], or `null` without a valid `package_id`. A
  /// missing or invalid `days` is left out (the server asks for it only
  /// when the package needs it, with `days_required`).
  static CheckoutRequest? fromUri(Uri uri) {
    final query = uri.queryParameters;
    final packageId = readInt(query['package_id']);
    if (packageId == null || packageId <= 0) return null;
    final days = readInt(query['days']);
    return CheckoutRequest(
      packageId: packageId,
      days: days != null && days > 0 ? days : null,
      slug: readNonEmptyString(query['slug']),
    );
  }

  final int packageId;
  final int? days;

  /// The destination page the offer comes from. Only a fallback for the
  /// summary's name and flag while the server doesn't send the options'
  /// `destination` yet. `null` when unknown (for example an old link).
  final String? slug;

  @override
  bool operator ==(Object other) =>
      other is CheckoutRequest &&
      other.packageId == packageId &&
      other.days == days &&
      other.slug == slug;

  @override
  int get hashCode => Object.hash(packageId, days, slug);

  @override
  String toString() => 'CheckoutRequest($packageId, $days, $slug)';
}

enum CheckoutStep {
  /// `GET /checkout/options` is in flight, with nothing to show yet.
  loading,

  /// The options didn't load: [CheckoutState.loadError].
  loadError,

  /// The options are shown; "Pay now" may be tapped.
  options,

  /// `POST /orders` is in flight.
  submitting,

  /// The order exists: [CheckoutState.order] (04b).
  ordered,
}

@immutable
class CheckoutState {
  const CheckoutState._({
    required this.step,
    this.options,
    this.loadError,
    this.order,
    this.submitError,
    this.couponBusy = false,
    this.couponReason,
    this.couponError,
  });

  const CheckoutState.loading() : this._(step: CheckoutStep.loading);

  const CheckoutState.loadError(Object error)
    : this._(step: CheckoutStep.loadError, loadError: error);

  const CheckoutState.options(
    CheckoutOptions options, {
    ApiException? error,
    bool couponBusy = false,
    CouponReason? couponReason,
    ApiException? couponError,
  }) : this._(
         step: CheckoutStep.options,
         options: options,
         submitError: error,
         couponBusy: couponBusy,
         couponReason: couponReason,
         couponError: couponError,
       );

  const CheckoutState.submitting(CheckoutOptions options)
    : this._(step: CheckoutStep.submitting, options: options);

  const CheckoutState.ordered(CheckoutOptions options, Order order)
    : this._(step: CheckoutStep.ordered, options: options, order: order);

  final CheckoutStep step;

  /// Set from [CheckoutStep.options] on.
  final CheckoutOptions? options;

  /// Set on [CheckoutStep.loadError].
  final Object? loadError;

  /// Set on [CheckoutStep.ordered].
  final Order? order;

  /// Why the last "Pay now" failed, on [CheckoutStep.options].
  final ApiException? submitError;

  /// An "Apply" or "Remove" is reloading the options.
  final bool couponBusy;

  /// Why the code wasn't used: the options' `coupon.reason`, or the 422
  /// `coupon_*` of `POST /orders`. Shown under the promo field.
  final CouponReason? couponReason;

  /// "Apply" or "Remove" didn't reach the server (or failed otherwise).
  /// Shown under the promo field.
  final ApiException? couponError;

  /// The method the customer pays with. CliQ is the only one in the MVP.
  PaymentMethodOption? get method => options?.cliq;

  /// The code the options were priced with, when it was applied.
  /// `POST /orders` sends only this one.
  String? get appliedCoupon {
    final code = options?.couponCode;
    return code != null && (method?.couponApplied ?? false) ? code : null;
  }

  /// Whether "Apply" and "Remove" can be tapped.
  bool get canEditCoupon => step == CheckoutStep.options && !couponBusy;

  /// Whether "Pay now" can be tapped.
  bool get canPay =>
      step == CheckoutStep.options &&
      !couponBusy &&
      (method?.available ?? false);

  @override
  bool operator ==(Object other) =>
      other is CheckoutState &&
      other.step == step &&
      identical(other.options, options) &&
      other.loadError == loadError &&
      identical(other.order, order) &&
      other.submitError == submitError &&
      other.couponBusy == couponBusy &&
      other.couponReason == couponReason &&
      other.couponError == couponError;

  @override
  int get hashCode => Object.hash(
    step,
    options,
    loadError,
    order,
    submitError,
    couponBusy,
    couponReason,
    couponError,
  );

  @override
  String toString() => 'CheckoutState(${step.name})';
}

/// Loads the options for one [CheckoutRequest] and creates the order.
class CheckoutController extends Notifier<CheckoutState> {
  CheckoutController(this.request);

  final CheckoutRequest request;

  /// Bumped by every load, so an answer to an older one is dropped.
  int _load = 0;

  @override
  CheckoutState build() {
    _fetch();
    return const CheckoutState.loading();
  }

  /// Loads the options again after a failure.
  void retry() {
    if (state.step != CheckoutStep.loadError) return;
    state = const CheckoutState.loading();
    _fetch();
  }

  Future<void> _fetch() async {
    final load = ++_load;
    try {
      final options = await ref
          .read(checkoutRepositoryProvider)
          .options(request.packageId, request.days);
      if (ref.mounted && load == _load) {
        state = CheckoutState.options(options);
      }
    } on ApiException catch (e) {
      if (ref.mounted && load == _load) state = CheckoutState.loadError(e);
    }
  }

  /// "Apply": reloads the options with [code], trimmed and upper-cased. A
  /// code the server doesn't apply comes back with its reason and the
  /// prices without it. Does nothing for a blank code or while another
  /// request is in flight.
  Future<void> applyCoupon(String code) async {
    final normalized = CheckoutRepository.normalizeCoupon(code);
    if (normalized == null || !state.canEditCoupon) return;
    await _reprice(normalized);
  }

  /// "Remove": reloads the options without the code.
  Future<void> removeCoupon() async {
    if (!state.canEditCoupon || state.options?.couponCode == null) return;
    await _reprice(null);
  }

  /// Reloads the options with [code] (or none), staying on `options`.
  /// Returns whether it worked; on failure the previous options stay, with
  /// the error under the promo field.
  Future<bool> _reprice(String? code, {CouponReason? reason}) async {
    final previous = state.options!;
    state = CheckoutState.options(
      previous,
      couponBusy: true,
      couponReason: reason,
    );
    final load = ++_load;
    try {
      final options = await ref
          .read(checkoutRepositoryProvider)
          .options(request.packageId, request.days, couponCode: code);
      if (!ref.mounted || load != _load) return false;
      final coupon = options.cliq?.coupon;
      state = CheckoutState.options(
        options,
        couponReason:
            reason ?? (coupon?.applied ?? true ? null : coupon?.reason),
      );
      return true;
    } on ApiException catch (e) {
      if (ref.mounted && load == _load) {
        state = CheckoutState.options(
          previous,
          couponReason: reason,
          couponError: e,
        );
      }
      return false;
    }
  }

  /// `POST /orders` with CliQ, and the applied code if any. Returns the
  /// order, or `null` when it failed (the state then has the error) or "Pay
  /// now" can't be tapped, for example while a request is in flight.
  ///
  /// A coupon error drops the code: the options reload without it and the
  /// reason shows under the promo field.
  Future<Order?> pay() async {
    if (!state.canPay) return null;
    final options = state.options!;
    final coupon = state.appliedCoupon;
    state = CheckoutState.submitting(options);
    try {
      final order = await ref
          .read(checkoutRepositoryProvider)
          .createOrder(request.packageId, request.days, couponCode: coupon);
      if (ref.mounted) state = CheckoutState.ordered(options, order);
      return order;
    } on ApiException catch (e) {
      if (!ref.mounted) return null;
      final reason = CouponReason.tryParse(e.errorCode);
      if (reason == null) {
        state = CheckoutState.options(options, error: e);
        return null;
      }
      state = CheckoutState.options(options);
      if (!await _reprice(null, reason: reason) && ref.mounted) {
        // The prices on screen still include the refused code: don't let
        // "Pay now" send it again.
        state = CheckoutState.loadError(state.couponError!);
      }
      return null;
    }
  }

  /// Forgets the last order error, once the page has shown it.
  void clearError() {
    final options = state.options;
    if (state.step == CheckoutStep.options &&
        state.submitError != null &&
        options != null) {
      state = CheckoutState.options(
        options,
        couponBusy: state.couponBusy,
        couponReason: state.couponReason,
        couponError: state.couponError,
      );
    }
  }
}

/// One checkout page's controller, disposed with the page.
final checkoutControllerProvider = NotifierProvider.autoDispose
    .family<CheckoutController, CheckoutState, CheckoutRequest>(
      CheckoutController.new,
    );
