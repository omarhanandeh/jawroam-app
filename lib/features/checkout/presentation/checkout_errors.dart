// What checkout says when something stops the purchase: a message for each
// CliQ `unavailable_reason` (API.md §6.1), and what to do when the options
// don't load.

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/checkout_options.dart';

/// The `error_code`s checkout reacts to (API.md §6.1, §6.2).
abstract final class CheckoutErrorCode {
  static const String packageNotFound = 'package_not_found';
  static const String daysRequired = 'days_required';
}

/// The message under the disabled CliQ card for [reason].
String unavailableReasonMessage(AppLocalizations t, UnavailableReason reason) =>
    switch (reason) {
      UnavailableReason.cliqUnavailable => t.cliqUnavailableUnavailable,
      UnavailableReason.cliqJordanOnly => t.cliqUnavailableJordanOnly,
      UnavailableReason.cliqJordanPackage => t.cliqUnavailableJordanPackage,
      UnavailableReason.packageNotSupported => t.cliqUnavailablePackage,
      UnavailableReason.cliqDisabled => t.cliqUnavailableDisabled,
      UnavailableReason.cliqDailyLimit => t.cliqUnavailableDailyLimit,
      UnavailableReason.unknown => t.cliqUnavailableOther,
    };

/// How the page handles options that didn't load.
enum CheckoutLoadFailure {
  /// The package is gone (404 `package_not_found`): "Back to store".
  packageGone,

  /// The link asked for something the server refuses (`days_required`,
  /// `validation_failed`): "Back to package".
  badRequest,

  /// Anything else, such as no connection: the error with retry.
  retryable,
}

CheckoutLoadFailure loadFailureFor(Object? error) => switch (error) {
  ApiException(errorCode: CheckoutErrorCode.packageNotFound) =>
    CheckoutLoadFailure.packageGone,
  ApiException(
    errorCode: CheckoutErrorCode.daysRequired || ApiErrorCode.validationFailed,
  ) =>
    CheckoutLoadFailure.badRequest,
  _ => CheckoutLoadFailure.retryable,
};

/// The `POST /orders` codes checkout reacts to beyond the CliQ reasons
/// (API.md §6.2).
abstract final class OrderErrorCode {
  static const String currencyUnavailable = 'currency_unavailable';
}

/// How the page handles a failed "Pay now" (API.md §6.2). The coupon codes
/// never get here: they go under the promo field (T-3.6).
enum PayFailureKind {
  /// The five CliQ refusals and the daily limit: the CliQ card turns
  /// disabled with its reason ([PayFailure.reason]). No retry.
  blocked,

  /// 503 `currency_unavailable`: "try again later", with retry.
  tryLater,

  /// 404 `package_not_found`: "Back to store".
  packageGone,

  /// `days_required`, `validation_failed`: "Back to package".
  badRequest,

  /// No answer (offline, timeout): retry, which first looks for the order.
  offline,

  /// Anything else: the server's message, retry and WhatsApp.
  unknown,
}

class PayFailure {
  const PayFailure(this.kind, this.error, {this.reason});

  final PayFailureKind kind;
  final ApiException error;

  /// For [PayFailureKind.blocked].
  final UnavailableReason? reason;

  /// Whether "Pay now" can be tapped again.
  bool get canRetry => switch (kind) {
    PayFailureKind.tryLater ||
    PayFailureKind.offline ||
    PayFailureKind.unknown => true,
    PayFailureKind.blocked ||
    PayFailureKind.packageGone ||
    PayFailureKind.badRequest => false,
  };
}

PayFailure payFailureFor(ApiException e) {
  final reason = UnavailableReason.parse(e.errorCode);
  if (reason != UnavailableReason.unknown) {
    return PayFailure(PayFailureKind.blocked, e, reason: reason);
  }
  final kind = switch (e.errorCode) {
    OrderErrorCode.currencyUnavailable => PayFailureKind.tryLater,
    CheckoutErrorCode.packageNotFound => PayFailureKind.packageGone,
    CheckoutErrorCode.daysRequired ||
    ApiErrorCode.validationFailed => PayFailureKind.badRequest,
    ApiErrorCode.networkError => PayFailureKind.offline,
    _ => PayFailureKind.unknown,
  };
  return PayFailure(kind, e);
}

/// The message for [failure], shown next to the CliQ card.
String payFailureMessage(AppLocalizations t, PayFailure failure) =>
    switch (failure.kind) {
      PayFailureKind.blocked => unavailableReasonMessage(t, failure.reason!),
      PayFailureKind.tryLater => t.payErrorTryLater,
      PayFailureKind.packageGone => t.checkoutPackageGoneTitle,
      PayFailureKind.badRequest => t.payErrorBadRequest,
      PayFailureKind.offline => t.errorOfflineMessage,
      PayFailureKind.unknown => _serverMessage(t, failure.error),
    };

String _serverMessage(AppLocalizations t, ApiException e) {
  final message = e.message?.trim() ?? '';
  return message.isEmpty ? t.errorGenericMessage : message;
}

/// The message under the promo field for [reason]. The three informational
/// reasons ([CouponReason.isInformational]) are worded as information.
String couponReasonMessage(AppLocalizations t, CouponReason reason) =>
    switch (reason) {
      CouponReason.invalid => t.couponInvalid,
      CouponReason.expired => t.couponExpired,
      CouponReason.usedUp => t.couponUsedUp,
      CouponReason.customerLimit => t.couponCustomerLimit,
      CouponReason.notForPackage => t.couponNotForPackage,
      CouponReason.notForPaymentMethod => t.couponNotForPaymentMethod,
      CouponReason.packageOfferBetter => t.couponPackageOfferBetter,
      CouponReason.noSaving => t.couponNoSaving,
      CouponReason.belowMinimumPrice => t.couponBelowMinimumPrice,
      CouponReason.unknown => t.couponUnknown,
    };

/// The message under the promo field when "Apply" or "Remove" failed.
String couponRequestErrorMessage(AppLocalizations t, ApiException e) =>
    e.errorCode == ApiErrorCode.networkError
    ? t.errorOfflineMessage
    : t.errorGenericMessage;
