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
// "Pay now" works only on `options` with CliQ available, no promo-code
// request in flight and "جهازي بيدعم eSIM" ticked (esim_confirmation.dart). The per-code order errors (T-3.7) build on this.
//
// Promo code (T-3.6): "Apply" and "Remove" reload the options with or
// without `coupon_code` while the page stays on `options` ([couponBusy]).
// `POST /orders` sends the code only when the last options had it applied.
// A 422 `coupon_*` from `POST /orders` shows its reason under the field,
// drops the code and reloads the options; the customer taps "Pay now" again.
//
// A `POST /orders` whose answer was lost or unreadable may have created the
// order: the controller looks for it (`GET /esims?status=awaiting_payment`,
// on the server's clock) before it lets "Pay now" post again. Every post of
// one checkout carries the same `Idempotency-Key`, so the server answers a
// repeat with the first order (200, handled like 201). 429
// `cliq_daily_limit` names today's open order: it opens in place when it's
// this checkout's, otherwise the page offers it (open_order_card.dart), as
// it does for the options' `open_order`.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/json_read.dart';
import '../../../core/models/money.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/push/push_permission.dart';
import '../../../core/network/server_clock.dart';
import '../../esims/data/orders_repository.dart';
import '../../esims/presentation/esims_controller.dart';
import '../data/checkout_repository.dart';
import '../domain/checkout_options.dart';
import '../../device_check/domain/compat_state.dart';
import '../domain/order.dart';
import 'checkout_errors.dart';
import 'esim_confirmation.dart';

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
    this.failedOpenOrder,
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
    OpenOrderRef? openOrder,
  }) : this._(
         step: CheckoutStep.options,
         options: options,
         submitError: error,
         couponBusy: couponBusy,
         couponReason: couponReason,
         couponError: couponError,
         failedOpenOrder: openOrder,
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

  /// Why the last "Pay now" failed, on [CheckoutStep.options]. Never a
  /// coupon error: those go to [couponReason].
  final ApiException? submitError;

  /// What the page does about [submitError].
  PayFailure? get payFailure =>
      submitError == null ? null : payFailureFor(submitError!);

  /// An "Apply" or "Remove" is reloading the options.
  final bool couponBusy;

  /// Why the code wasn't used: the options' `coupon.reason`, or the 422
  /// `coupon_*` of `POST /orders`. Shown under the promo field.
  final CouponReason? couponReason;

  /// "Apply" or "Remove" didn't reach the server (or failed otherwise).
  /// Shown under the promo field.
  final ApiException? couponError;

  /// Today's open order named by a 429 `cliq_daily_limit` of "Pay now"
  /// (API.md §6.2), when it couldn't be opened in place.
  final OpenOrderRef? failedOpenOrder;

  /// The method the customer pays with. CliQ is the only one in the MVP.
  PaymentMethodOption? get method => options?.cliq;

  /// The CliQ order that used up today's limit, to offer next to the
  /// disabled CliQ card: from the last "Pay now", or from the options'
  /// `open_order` (API.md §6.1). `null` when CliQ isn't blocked by the
  /// daily limit, or there's nothing to open.
  OpenOrderRef? get openOrder => failedOpenOrder ?? method?.openOrder;

  /// The code the options were priced with, when it was applied.
  /// `POST /orders` sends only this one.
  String? get appliedCoupon {
    final code = options?.couponCode;
    return code != null && (method?.couponApplied ?? false) ? code : null;
  }

  /// Whether "Apply" and "Remove" can be tapped.
  bool get canEditCoupon => step == CheckoutStep.options && !couponBusy;

  /// Whether "Pay now" can be tapped. It stays disabled after an error
  /// that a second try can't fix (a CliQ refusal, the daily limit, a gone
  /// package or a bad request).
  bool get canPay =>
      step == CheckoutStep.options &&
      !couponBusy &&
      (method?.available ?? false) &&
      (payFailure?.canRetry ?? true);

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
      other.couponError == couponError &&
      other.failedOpenOrder == failedOpenOrder;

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
    failedOpenOrder,
  );

  @override
  String toString() => 'CheckoutState(${step.name})';
}

/// Loads the options for one [CheckoutRequest] and creates the order.
class CheckoutController extends Notifier<CheckoutState> {
  CheckoutController(this.request);

  final CheckoutRequest request;

  /// This checkout's `Idempotency-Key` (UUID v4), the same on every
  /// `POST /orders` until the page closes: also after a lost answer, and
  /// after a refused coupon, since the first post may still have created the
  /// order. Another package or other days are another [request], and coming
  /// back to a closed checkout is a new controller, so both get a new key.
  final String _idempotencyKey = const Uuid().v4();

  /// Bumped by every load, so an answer to an older one is dropped.
  int _load = 0;

  @override
  CheckoutState build() {
    // Keeps the customer's answer to "جهازي بيدعم eSIM" for [pay], without
    // loading the options again when it changes.
    ref.listen(esimConfirmationProvider(request), (_, _) {});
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

  bool get _esimConfirmed => esimConfirmed(
    ref.read(esimConfirmationProvider(request)),
    ref.read(compatStateProvider),
  );

  /// How recent an awaiting-payment order must be to count as the one a
  /// lost `POST /orders` response created. Measured on the server's clock
  /// ([serverClockProvider]), not the phone's.
  static const Duration recoveryWindow = Duration(minutes: 10);

  /// The waits before each lookup right after a `POST /orders` that may
  /// have created the order: at once, then twice more, because the server
  /// can commit the order after the app stopped waiting for the answer.
  static List<Duration> lookupDelays = const [
    Duration.zero,
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  /// The last `POST /orders` may have created the order without the app
  /// reading its answer. While it's set, "Pay now" looks for the order
  /// first and posts again only once the list has loaded without it.
  bool _maybeCreated = false;

  /// Whether a failed `POST /orders` may still have created the order:
  /// there was no answer (offline, timeout, cancelled), the server failed
  /// after possibly committing (5xx, or a proxy's error page), or it
  /// answered 2xx with a body the app couldn't read. The errors the server
  /// raises before creating anything (4xx, 503 `maintenance`,
  /// 503 `currency_unavailable`) are `false`.
  static bool mayHaveCreated(ApiException e) {
    if (e.errorCode == ApiErrorCode.networkError ||
        e.errorCode == ApiErrorCode.cancelled) {
      return true;
    }
    final status = e.statusCode;
    if (status == null) return false;
    if (status >= 200 && status < 300) return true;
    if (status < 500) return false;
    return e.errorCode != ApiErrorCode.maintenance &&
        e.errorCode != OrderErrorCode.currencyUnavailable;
  }

  /// `POST /orders` with CliQ, and the applied code if any. Returns the
  /// order, or `null` when it failed (the state then has the error) or "Pay
  /// now" can't be tapped, for example while a request is in flight or
  /// before "جهازي بيدعم eSIM" is ticked.
  ///
  /// - A coupon error drops the code: the options reload without it and the
  ///   reason shows under the promo field.
  /// - When the answer was lost or unreadable ([mayHaveCreated]), the order
  ///   may exist: it looks for it with `GET /esims?status=awaiting_payment`
  ///   ([lookupDelays]) and opens it instead of creating another. Until a
  ///   lookup has loaded the list, "Pay now" only looks again (API.md §6.2).
  /// - 429 `cliq_daily_limit` names today's open order (`data.order_id`):
  ///   when it's this package's and awaits payment it opens like a created
  ///   order, with its transfer details; otherwise [CheckoutState.openOrder]
  ///   offers to open it.
  Future<Order?> pay() async {
    if (!state.canPay || !_esimConfirmed) return null;
    final options = state.options!;
    final coupon = state.appliedCoupon;
    state = CheckoutState.submitting(options);

    if (_maybeCreated) {
      final Order? found;
      try {
        found = await _findCreated();
      } on ApiException catch (e) {
        // Still unknown: no new order until a lookup gets through.
        if (ref.mounted) state = CheckoutState.options(options, error: e);
        return null;
      }
      if (!ref.mounted) return null;
      if (found != null) return _ordered(options, found);
      // The list loaded without it. Posting again is safe: if the order
      // turns up after all, the server answers the same key with it.
      _maybeCreated = false;
    }

    try {
      final order = await ref
          .read(checkoutRepositoryProvider)
          .createOrder(
            request.packageId,
            request.days,
            idempotencyKey: _idempotencyKey,
            couponCode: coupon,
          );
      _maybeCreated = false;
      if (!ref.mounted) return order;
      return _ordered(options, order);
    } on ApiException catch (e) {
      if (!ref.mounted) return null;
      final reason = CouponReason.tryParse(e.errorCode);
      if (reason != null) {
        state = CheckoutState.options(options);
        if (!await _reprice(null, reason: reason) && ref.mounted) {
          // The prices on screen still include the refused code: don't let
          // "Pay now" send it again.
          state = CheckoutState.loadError(state.couponError!);
        }
        return null;
      }
      if (e.errorCode == UnavailableReason.cliqDailyLimit.wire) {
        _maybeCreated = false;
        return _openExisting(options, e);
      }
      if (mayHaveCreated(e)) {
        _maybeCreated = true;
        final found = await _lookUpAfterLoss();
        if (!ref.mounted) return null;
        if (found != null) return _ordered(options, found);
      }
      state = CheckoutState.options(options, error: e);
      return null;
    }
  }

  Order _ordered(CheckoutOptions options, Order order) {
    _maybeCreated = false;
    state = CheckoutState.ordered(_pricedAs(options, order), order);
    // شرائحي shows the new order without a pull to refresh.
    reloadEsims(ref);
    // 06 may ask for notifications for it.
    ref.read(ownNewOrdersProvider.notifier).add(order.id);
    return order;
  }

  /// [options] with the prices of [order]. A repeated purchase returns the
  /// first order at its own price (a code applied only the second time isn't
  /// on it, API.md §6.2), and the page must show what to transfer.
  static CheckoutOptions _pricedAs(CheckoutOptions options, Order order) {
    final cliq = options.cliq;
    final price = order.price;
    if (cliq == null || price == null || price == cliq.total) return options;
    final discount = order.discount;
    final code = discount?.couponCode;
    final zero = Money(0, price.currency);
    return CheckoutOptions(
      package: options.package,
      methods: [
        PaymentMethodOption(
          method: cliq.method,
          available: cliq.available,
          unavailableReason: cliq.unavailableReason,
          original: discount?.original ?? price,
          packageDiscount: discount?.packageDiscount ?? zero,
          couponDiscount: discount?.couponDiscount ?? zero,
          paymentDiscount: discount?.paymentDiscount ?? zero,
          paymentDiscountPercent: cliq.paymentDiscountPercent,
          total: price,
          coupon: code == null
              ? null
              : const CouponState(
                  applied: true,
                  reason: null,
                  percentage: null,
                  reducedByFloor: false,
                ),
        ),
      ],
      couponCode: code,
      contactPhone: options.contactPhone,
      destination: options.destination,
    );
  }

  /// After 429 `cliq_daily_limit`: opens today's order in place when it's
  /// the one this checkout would create (same package, awaiting payment,
  /// with its transfer details), which is what a lost answer leaves behind.
  /// Any other open order is offered through [CheckoutState.openOrder].
  Future<Order?> _openExisting(CheckoutOptions options, ApiException e) async {
    var open = OpenOrderRef.fromJsonOrNull(e.data);
    if (open != null) {
      try {
        final order = await ref
            .read(ordersRepositoryProvider)
            .get(open.orderId);
        if (!ref.mounted) return null;
        if (order.status == OrderStatus.awaitingPayment &&
            order.cliq != null &&
            order.package.packageId == request.packageId) {
          return _ordered(options, order);
        }
        open = OpenOrderRef(orderId: order.id, status: order.status);
      } on ApiException {
        // The card still opens the order by its id.
        if (!ref.mounted) return null;
      }
    }
    state = CheckoutState.options(options, error: e, openOrder: open);
    return null;
  }

  /// Whether [order] is for another period of a per-day unlimited package,
  /// which is another offer.
  bool _otherDays(Order order) {
    final asked = request.days;
    final days = order.package.days;
    return asked != null && days != null && asked != days;
  }

  /// Looks for the order right after a lost answer, once per
  /// [lookupDelays]. Stops early when a lookup itself gets no answer (the
  /// phone is offline: waiting won't help); [_maybeCreated] stays set, so
  /// the next "Pay now" looks again.
  Future<Order?> _lookUpAfterLoss() async {
    for (final delay in lookupDelays) {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (!ref.mounted) return null;
      try {
        final found = await _findCreated();
        if (found != null) return found;
      } on ApiException catch (e) {
        if (e.errorCode == ApiErrorCode.networkError) return null;
      }
    }
    return null;
  }

  /// The order a lost `POST /orders` created: this offer, CliQ, awaiting
  /// payment and created within [recoveryWindow] of the server's time.
  /// Throws when the list can't be loaded.
  Future<Order?> _findCreated() async {
    final orders = ref.read(ordersRepositoryProvider);
    final page = await orders.list(status: OrderStatus.awaitingPayment);
    final since = ref.read(serverClockProvider).now().subtract(recoveryWindow);
    for (final order in page.items) {
      final created = order.createdAt;
      if (order.paymentMethod != OrderPaymentMethod.cliq ||
          order.status != OrderStatus.awaitingPayment ||
          order.package.packageId != request.packageId ||
          _otherDays(order) ||
          created == null ||
          created.isBefore(since)) {
        continue;
      }
      // The list may leave the CliQ details out; the order itself has them.
      return order.cliq != null ? order : await orders.get(order.id);
    }
    return null;
  }
}

/// One checkout page's controller, disposed with the page.
final checkoutControllerProvider = NotifierProvider.autoDispose
    .family<CheckoutController, CheckoutState, CheckoutRequest>(
      CheckoutController.new,
    );
