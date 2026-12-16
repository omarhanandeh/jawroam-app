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
String unavailableReasonMessage(
  AppLocalizations t,
  UnavailableReason reason,
) => switch (reason) {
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

/// The text for a failed "Pay now" until T-3.7 gives each code its own:
/// the server's message, or the offline or generic text.
String payErrorMessage(AppLocalizations t, ApiException e) {
  if (e.errorCode == ApiErrorCode.networkError) return t.errorOfflineMessage;
  final message = e.message?.trim() ?? '';
  return message.isEmpty ? t.errorGenericMessage : message;
}
