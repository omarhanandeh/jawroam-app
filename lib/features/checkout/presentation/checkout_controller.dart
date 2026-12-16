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
// "Pay now" works only on `options` with CliQ available. The coupon state
// (T-3.6) and the per-code order errors (T-3.7) build on this.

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
  });

  const CheckoutState.loading() : this._(step: CheckoutStep.loading);

  const CheckoutState.loadError(Object error)
    : this._(step: CheckoutStep.loadError, loadError: error);

  const CheckoutState.options(CheckoutOptions options, {ApiException? error})
    : this._(
        step: CheckoutStep.options,
        options: options,
        submitError: error,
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

  /// The method the customer pays with. CliQ is the only one in the MVP.
  PaymentMethodOption? get method => options?.cliq;

  /// Whether "Pay now" can be tapped.
  bool get canPay =>
      step == CheckoutStep.options && (method?.available ?? false);

  @override
  bool operator ==(Object other) =>
      other is CheckoutState &&
      other.step == step &&
      identical(other.options, options) &&
      other.loadError == loadError &&
      identical(other.order, order) &&
      other.submitError == submitError;

  @override
  int get hashCode => Object.hash(step, options, loadError, order, submitError);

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

  /// `POST /orders` with CliQ. Returns the order, or `null` when it failed
  /// (the state then has the error) or "Pay now" can't be tapped, for
  /// example while an order is already in flight.
  Future<Order?> pay() async {
    if (!state.canPay) return null;
    final options = state.options!;
    state = CheckoutState.submitting(options);
    try {
      final order = await ref
          .read(checkoutRepositoryProvider)
          .createOrder(request.packageId, request.days);
      if (ref.mounted) state = CheckoutState.ordered(options, order);
      return order;
    } on ApiException catch (e) {
      if (ref.mounted) state = CheckoutState.options(options, error: e);
      return null;
    }
  }

  /// Forgets the last order error, once the page has shown it.
  void clearError() {
    final options = state.options;
    if (state.step == CheckoutStep.options &&
        state.submitError != null &&
        options != null) {
      state = CheckoutState.options(options);
    }
  }
}

/// One checkout page's controller, disposed with the page.
final checkoutControllerProvider = NotifierProvider.autoDispose
    .family<CheckoutController, CheckoutState, CheckoutRequest>(
      CheckoutController.new,
    );
