// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Jawroam';

  @override
  String get currencyJod => 'JOD';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left on your plan',
      one: '1 day left on your plan',
      zero: 'Plan expired',
    );
    return '$_temp0';
  }

  @override
  String get dataUnlimited => 'Unlimited';

  @override
  String packageTitle(String destination, String data, String days) {
    return '$destination • $data • $days';
  }

  @override
  String dataGb(String amount) {
    return '$amount GB';
  }

  @override
  String dataMb(String amount) {
    return '$amount MB';
  }

  @override
  String packageDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get tabStore => 'Store';

  @override
  String get tabEsims => 'My eSIMs';

  @override
  String get tabAccount => 'Account';

  @override
  String get sessionExpiredMessage =>
      'Your session has expired. Please sign in again.';

  @override
  String get buttonLoading => 'Sending…';

  @override
  String get ctaTotal => 'Total';

  @override
  String get passwordShow => 'Show password';

  @override
  String get passwordHide => 'Hide password';

  @override
  String get searchClear => 'Clear search';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionLogin => 'Log in';

  @override
  String get loadingLabel => 'Loading';

  @override
  String get errorOfflineTitle => 'No internet connection';

  @override
  String get errorOfflineMessage =>
      'Check your internet connection and try again.';

  @override
  String get errorGenericTitle => 'Something went wrong';

  @override
  String get errorGenericMessage =>
      'We couldn’t finish your request. Please try again in a moment.';

  @override
  String get guestPromptTitle => 'Log in to continue';

  @override
  String get guestPromptSubtitle =>
      'Log in to see your eSIMs and orders and manage your account.';

  @override
  String get orderStatusAwaitingPayment => 'Awaiting payment';

  @override
  String get orderStatusProcessing => 'Processing';

  @override
  String get orderStatusReady => 'Ready to install';

  @override
  String get orderStatusActive => 'Active';

  @override
  String get orderStatusExpired => 'Expired';

  @override
  String get orderStatusCancelled => 'Cancelled';

  @override
  String get orderStatusFailed => 'Failed';

  @override
  String get whatsappFabLabel => 'Chat with us on WhatsApp';

  @override
  String get whatsappCardTitle => 'Chat with us on WhatsApp';

  @override
  String get whatsappCardSubtitle => 'Our team is here to help 24/7';

  @override
  String get whatsappCardAction => 'Start chat';

  @override
  String get whatsappContactUs => 'Contact us';

  @override
  String get whatsappOpenFailed => 'Couldn’t open WhatsApp';

  @override
  String get splashTagline => 'Internet with you wherever you travel';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredSubtitle =>
      'This version is no longer supported. Update Jawroam from the store to keep using it.';

  @override
  String get updateRequiredAction => 'Update app';

  @override
  String get updateRequiredStoreFailed =>
      'We couldn’t open the store. Please update the app from the store directly.';

  @override
  String get priceFrom => 'from';

  @override
  String destinationCountriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count countries',
      one: '1 country',
    );
    return '$_temp0';
  }

  @override
  String get destinationPopularBadge => 'Popular';

  @override
  String destinationRowLabel(String name, String price) {
    return '$name, from $price';
  }

  @override
  String flagStackMoreLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more countries',
      one: 'and 1 more country',
    );
    return '$_temp0';
  }

  @override
  String get linkOpenFailed => 'Couldn’t open the link';

  @override
  String promoCarouselSlideLabel(String title, int index, int count) {
    return '$title, $index of $count';
  }

  @override
  String get compatSupported => 'Your phone supports eSIM';

  @override
  String compatSupportedDevice(String device) {
    return 'Your $device supports eSIM';
  }

  @override
  String get compatUnknown => 'Does your phone support eSIM?';

  @override
  String get compatUnsupported => 'Your phone doesn’t support eSIM';

  @override
  String compatUnsupportedDevice(String device) {
    return 'Your $device doesn’t support eSIM';
  }

  @override
  String get compatCheck => 'Check';

  @override
  String get compatCheckAnother => 'Check another device';

  @override
  String get storeSearchHint => 'Where do you need an eSIM?';

  @override
  String get storeTabCountries => 'Countries';

  @override
  String get storeTabRegions => 'Regions';

  @override
  String get storeTabGlobal => 'Global';

  @override
  String get storeMostPopular => 'Most popular';

  @override
  String get storeFeaturedRegions => 'Featured destinations';

  @override
  String storeShowAllCountries(String count) {
    return 'Show all countries ($count)';
  }

  @override
  String get storeListEmpty => 'No destinations here yet';

  @override
  String get storeDestinationsFailed => 'We couldn’t load the destinations';

  @override
  String get allDestinationsTitle => 'All destinations';

  @override
  String get allDestinationsSearchHint => 'Search for a destination…';

  @override
  String allDestinationsRegionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions',
      one: '1 region',
    );
    return '$_temp0';
  }

  @override
  String allDestinationsGlobalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count global plans',
      one: '1 global plan',
    );
    return '$_temp0';
  }

  @override
  String get allDestinationsNoResults => 'No results';

  @override
  String get allDestinationsNoResultsHint => 'Try searching in another tab';

  @override
  String heroStripCountries(String countries) {
    return '$countries on one eSIM';
  }

  @override
  String heroStripOperatorsLabel(String operators) {
    return 'Networks: $operators';
  }

  @override
  String get heroChipStartsOnFirstUse => 'Starts on first use';

  @override
  String get packageCardUnlimited => 'Unlimited ∞';

  @override
  String packageCardValidity(String days) {
    return 'Valid for $days';
  }

  @override
  String packageCardCap(String data) {
    return '$data high speed';
  }

  @override
  String packageCardCapDaily(String data) {
    return '$data high speed per day';
  }

  @override
  String packageCardCapThen(String cap, String speed) {
    return '$cap, then $speed';
  }

  @override
  String get bestValueBadge => 'Best value';

  @override
  String get durationChipAll => 'All';

  @override
  String packageOffersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plans',
      one: '1 plan',
    );
    return '$_temp0';
  }

  @override
  String durationChipLabel(String duration, String plans) {
    return '$duration, $plans';
  }

  @override
  String get packagesTabData => 'Data plans';

  @override
  String get packagesTabUnlimited => 'Unlimited';

  @override
  String packagesContinue(String price) {
    return 'Continue • $price';
  }

  @override
  String get packagesEmpty => 'No plans for this destination yet';

  @override
  String coveringRegionsTitle(String country) {
    return 'Regional plans that include $country';
  }

  @override
  String get packagesFeatureQr => 'Install with QR';

  @override
  String get packagesFeatureSupport => '24/7 WhatsApp support';

  @override
  String get packagesFeatureArrival => 'Turn it on when you land';

  @override
  String coveredCountriesTitle(int count) {
    return 'Covered countries ($count)';
  }

  @override
  String get coveredCountriesSearchHint => 'Search for a country';

  @override
  String get coveredCountriesNoResults => 'No country matches your search';

  @override
  String get coveredCountriesNote =>
      'The eSIM switches to the local network on its own as you move between countries';

  @override
  String get deviceCheckTitle => 'Device check';

  @override
  String get deviceCheckSubtitle =>
      'Make sure the phone supports eSIM before you buy';

  @override
  String get deviceCheckCurrentDevice => 'Your device';

  @override
  String get deviceCheckThisPhone => 'Your phone';

  @override
  String get deviceCheckChecking => 'Checking your phone';

  @override
  String get deviceCheckBadgeSupported => 'Supports eSIM';

  @override
  String get deviceCheckBadgeUnsupported => 'No eSIM';

  @override
  String get deviceCheckWhy => 'Why?';

  @override
  String get deviceCheckUnknownTitle => 'We couldn\'t confirm your phone';

  @override
  String deviceCheckUnknownBody(String code) {
    return 'Look for your model in the list, or dial $code in your phone app: if an EID shows, your phone supports eSIM.';
  }

  @override
  String get deviceCheckFindMyPhone => 'Find your phone';

  @override
  String get deviceCheckSearchHint => 'Search for a model, e.g. Galaxy S23';

  @override
  String get deviceCheckAllBrands => 'All';

  @override
  String deviceCheckPopularCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count popular phones',
      one: '1 popular phone',
    );
    return '$_temp0';
  }

  @override
  String deviceCheckDevicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phones',
      one: '1 phone',
    );
    return '$_temp0';
  }

  @override
  String get deviceCheckShowAll => 'Show all';

  @override
  String get deviceCheckYourDevice => 'Yours';

  @override
  String get deviceCheckRowVaries => 'Depends on where it was bought';

  @override
  String get deviceCheckRowUnsupported => 'Doesn\'t support eSIM';

  @override
  String get deviceCheckRowSupportedSemantics => 'Supports eSIM';

  @override
  String get deviceCheckNoResultsTitle => 'We couldn\'t find that model';

  @override
  String get deviceCheckNoResultsSubtitle =>
      'Try simpler words, or check your phone with the dial code below.';

  @override
  String get deviceCheckShowAllDevices => 'Show all devices';

  @override
  String get deviceCheckTipTitle => 'A sure way to check';

  @override
  String deviceCheckTipBody(String code) {
    return 'Dial $code in your phone app. If an EID shows, your phone supports eSIM.';
  }

  @override
  String get deviceCheckSupportMessage =>
      'Hi, I\'d like to check whether my phone supports eSIM.';

  @override
  String deviceSheetSupportedTitle(String device) {
    return '$device supports eSIM';
  }

  @override
  String get deviceSheetSupportedSubtitle =>
      'You can buy and install your eSIM with no trouble';

  @override
  String get deviceSheetSupportedTip =>
      'Keep the phone online while you install';

  @override
  String get deviceSheetBrowsePackages => 'Browse packages';

  @override
  String get deviceSheetCheckAnother => 'Check another device';

  @override
  String deviceSheetUnsupportedTitle(String device) {
    return '$device doesn\'t support eSIM';
  }

  @override
  String get deviceSheetUnsupportedSubtitle =>
      'Sorry, this phone doesn\'t have eSIM';

  @override
  String get deviceSheetUnsupportedTip =>
      'If you have another phone that supports eSIM, you can buy the eSIM and install it there';

  @override
  String deviceSheetVariesTitle(String device) {
    return '$device: depends on the version';
  }

  @override
  String get deviceSheetVariesSubtitle =>
      'Some versions of this phone support eSIM and some don\'t';

  @override
  String deviceSheetVariesTipDial(String code) {
    return 'Dial $code in your phone app. If an EID shows, it supports eSIM';
  }

  @override
  String get deviceSheetVariesTipApp =>
      'Or open the Jawroam app on that phone and we\'ll check it for you';

  @override
  String get webViewErrorTitle => 'Couldn\'t open the page';

  @override
  String get phoneHint => '7X XXX XXXX';

  @override
  String get phoneCountryJordan => 'Jordan +962';

  @override
  String get phoneVerified => 'Verified';

  @override
  String get phoneInvalid =>
      'Enter a valid Jordanian mobile number, like 79 123 4567';

  @override
  String get phoneRequired => 'Enter your mobile number';

  @override
  String get passwordRequired => 'Enter your password';

  @override
  String get passwordNewRequired => 'Enter a new password';

  @override
  String get passwordCurrentRequired => 'Enter your current password';

  @override
  String get passwordTooWeak =>
      'Your password needs at least 8 characters and a number';

  @override
  String get passwordConfirmRequired =>
      'Type your password again to confirm it';

  @override
  String get registerNameRequired => 'Enter your full name';

  @override
  String get registerNameTooShort => 'Your name needs at least 2 characters';

  @override
  String get registerNameTooLong =>
      'That name is too long. Keep it to 100 characters or fewer.';

  @override
  String get registerTermsRequired =>
      'You need to agree to the Terms and Conditions to continue';

  @override
  String get verifyCodeIncomplete => 'Enter all 6 digits of the code';

  @override
  String get passwordHint => 'At least 8 characters';

  @override
  String get passwordStrengthWeak => 'Weak';

  @override
  String get passwordStrengthMedium => 'Medium';

  @override
  String get passwordStrengthStrong => 'Strong';

  @override
  String get passwordStrengthWeakTip =>
      'Add numbers, capitals and symbols to make it stronger';

  @override
  String get passwordStrengthMediumTip => 'Okay. Symbols make it stronger';

  @override
  String get passwordStrengthStrongTip => 'Great, that’s a strong password';

  @override
  String passwordStrengthLabel(String level) {
    return 'Password strength: $level';
  }

  @override
  String get passwordsMatch => 'Passwords match';

  @override
  String get passwordsDontMatch => 'Passwords don’t match';

  @override
  String get passwordRulesTitle => 'Password rules:';

  @override
  String get passwordRuleLengthNumber => 'At least 8 characters with a number';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Log in to get to your eSIMs';

  @override
  String get phoneLabel => 'Phone number';

  @override
  String get passwordLabel => 'Password';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginNoAccount => 'Don’t have an account?';

  @override
  String get loginCreateAccount => 'Create an account';

  @override
  String get loginTermsPrefix => 'By logging in, you agree to the ';

  @override
  String get loginTermsAnd => ' and the ';

  @override
  String get legalTerms => 'Terms';

  @override
  String get legalPrivacy => 'Privacy Policy';

  @override
  String get loginInvalidCredentials => 'Wrong phone number or password';

  @override
  String loginLocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes',
      one: '1 minute',
    );
    return 'Too many attempts. Try again in $_temp0';
  }

  @override
  String get loginSuspendedFallback =>
      'Your account is suspended. Contact us on WhatsApp.';

  @override
  String get languageSwitchLabel => 'العربية';

  @override
  String get registerTitle => 'Create your account';

  @override
  String get registerSubtitle => 'One step and you’re ready for your next trip';

  @override
  String get registerNameLabel => 'Full name';

  @override
  String get registerNameHint => 'e.g. Omar Ahmad';

  @override
  String get registerEmailLabel => 'Email';

  @override
  String get fieldOptional => 'Optional';

  @override
  String get registerEmailHint => 'name@example.com';

  @override
  String get registerEmailInvalid => 'That email doesn’t look right';

  @override
  String get registerPhoneHelper =>
      'We’ll send your eSIM to this number on WhatsApp';

  @override
  String get registerConfirmLabel => 'Confirm password';

  @override
  String get registerConfirmHint => 'Type your password again';

  @override
  String get registerTermsPrefix => 'I agree to the ';

  @override
  String get registerTermsLink => 'Terms and Conditions';

  @override
  String get registerTermsAnd => ' and the ';

  @override
  String get registerAcceptTermsLabel =>
      'Agree to the Terms and Conditions and the Privacy Policy';

  @override
  String get registerSubmit => 'Create account';

  @override
  String get registerHaveAccount => 'Already have an account?';

  @override
  String get registerLoginLink => 'Log in';

  @override
  String get registerPhoneTaken =>
      'You already have an account with this number';

  @override
  String get registerPhoneTakenLogin => 'Log in';

  @override
  String get accountNotFoundCreate => 'Create account';

  @override
  String get accountNotFoundFallback =>
      'We couldn’t find an account with this number';

  @override
  String get registerEmailTaken =>
      'This email is already used by another account';

  @override
  String get otpFieldLabel => 'Verification code';

  @override
  String get otpResendIn => 'Resend in ';

  @override
  String otpResendInLabel(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return 'You can resend in $_temp0';
  }

  @override
  String get otpResend => 'Send again';

  @override
  String get otpSendBySms => 'Send by SMS instead';

  @override
  String get otpSheetTitle => 'How do you want to get your code?';

  @override
  String get otpSheetEditPhone => 'Edit';

  @override
  String get otpSheetEditPhoneLabel => 'Edit phone number';

  @override
  String get otpChannelWhatsapp => 'WhatsApp';

  @override
  String get otpChannelWhatsappHint => 'Reaches you even outside Jordan';

  @override
  String get otpChannelSms => 'Text message (SMS)';

  @override
  String get otpChannelSmsHint => 'Sent straight to your number';

  @override
  String get otpChannelRecommended => 'Recommended';

  @override
  String get otpSendCode => 'Send code';

  @override
  String otpSendBlocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes',
      one: '1 minute',
    );
    return 'Too many codes requested. Try again in $_temp0';
  }

  @override
  String otpSendCooldown(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return 'Hang on, you can request a new code in $_temp0';
  }

  @override
  String get otpSendFailed => 'We couldn’t send the code. Please try again.';

  @override
  String get otpSentBySms =>
      'WhatsApp isn’t available for this number, so we sent the code by SMS';

  @override
  String get verifyTitle => 'Enter the verification code';

  @override
  String get verifySentWhatsapp => 'We sent a 6-digit code to your WhatsApp';

  @override
  String get verifySentSms => 'We sent a 6-digit code by SMS';

  @override
  String get verifyConfirm => 'Confirm';

  @override
  String verifyInvalidAttempts(int attempts) {
    String _temp0 = intl.Intl.pluralLogic(
      attempts,
      locale: localeName,
      other: '$attempts attempts',
      one: '1 attempt',
    );
    return 'Wrong code. $_temp0 left';
  }

  @override
  String get verifyInvalid => 'Wrong code. Please try again.';

  @override
  String get verifyExpired => 'This code has expired. Request a new one.';

  @override
  String get verifyMaxAttempts => 'Too many wrong tries. Request a new code.';

  @override
  String get verifyCodeGone =>
      'There’s no active code for this number. Request a new one.';

  @override
  String get verifyResent => 'We sent you a new code';

  @override
  String get verifyStartAgain => 'Please fill in your details again';

  @override
  String get whatsappHelpTitle => 'Need help?';

  @override
  String get whatsappHelpSubtitle => 'Our team is on WhatsApp 24/7';

  @override
  String get forgotTitle => 'Forgot your password?';

  @override
  String get forgotSubtitle =>
      'Enter your phone number and we’ll send you a code';

  @override
  String get forgotContinue => 'Continue';

  @override
  String get forgotBackToLogin => 'Back to login';

  @override
  String get resetTitle => 'New password';

  @override
  String get resetSubtitle =>
      'Choose a strong password you haven’t used before';

  @override
  String get resetPasswordLabel => 'New password';

  @override
  String get resetSave => 'Save password';

  @override
  String get resetSaved => 'Your new password is saved';

  @override
  String get resetTokenGone =>
      'Your time to change the password ran out. Request a new code.';

  @override
  String get resetStartAgain => 'Request a new code to change your password';

  @override
  String get legalTermsTitle => 'Terms & Conditions';

  @override
  String get copyAction => 'Copy';

  @override
  String get copiedShort => 'Copied';

  @override
  String get copiedToast => 'Copied';

  @override
  String copyValueSemantics(String label, String value) {
    return '$label: $value, tap to copy';
  }

  @override
  String get checkoutDeviceUnsupportedHint =>
      'Make sure you’re buying for another phone that supports eSIM';

  @override
  String get checkoutDeviceUnknownHint =>
      'Make sure the phone you’ll install it on supports eSIM';

  @override
  String get checkoutEsimConfirm => 'My phone supports eSIM';

  @override
  String get checkoutEsimConfirmWhat => 'What’s this?';

  @override
  String get checkoutEsimSheetTitle => 'Make sure your phone supports eSIM';

  @override
  String get checkoutEsimSheetBody =>
      'An eSIM only works on phones that support eSIM.';

  @override
  String get checkoutEsimSheetConfirm => 'My phone supports it, continue';

  @override
  String get checkoutEsimSheetCheck => 'Check my phone';

  @override
  String get checkoutTitle => 'Checkout';

  @override
  String get checkoutChange => 'Change';

  @override
  String get checkoutDataOnly => 'Data only, no phone number or calls';

  @override
  String get checkoutDeliveryTitle => 'Where should we send your eSIM?';

  @override
  String get checkoutWhatsappLabel => 'WhatsApp number';

  @override
  String get checkoutWhatsappHelper =>
      'We’ll send your eSIM and install steps on WhatsApp';

  @override
  String get checkoutPaymentTitle => 'Payment method';

  @override
  String get checkoutCliqSubtitle => 'Instant transfer from your bank app';

  @override
  String checkoutMethodDiscount(String percent) {
    return '$percent% off';
  }

  @override
  String get checkoutPackagePrice => 'Package price';

  @override
  String get checkoutPackageDiscount => 'Package discount';

  @override
  String get checkoutCouponDiscount => 'Promo code discount';

  @override
  String get checkoutPaymentDiscount => 'CliQ discount';

  @override
  String get checkoutTotal => 'Total';

  @override
  String get checkoutPayNow => 'Pay now';

  @override
  String get checkoutPaying => 'Preparing your order…';

  @override
  String get checkoutCompleteOrder => 'Complete order';

  @override
  String get checkoutCliqFootnote => 'You pay from your bank app via CliQ';

  @override
  String get cliqUnavailableUnavailable =>
      'CliQ isn’t available right now. Try again later or message us on WhatsApp.';

  @override
  String get cliqUnavailableJordanOnly =>
      'CliQ is only for accounts with a Jordanian number.';

  @override
  String get cliqUnavailablePackage => 'This package can’t be paid with CliQ.';

  @override
  String get cliqUnavailableDisabled =>
      'CliQ is turned off for your account. Message us on WhatsApp.';

  @override
  String get cliqUnavailableDailyLimit =>
      'You’ve reached today’s limit for CliQ orders. You can order again tomorrow.';

  @override
  String get cliqUnavailableOther => 'CliQ isn’t available for this order.';

  @override
  String get checkoutNoMethodTitle => 'No payment method available';

  @override
  String get checkoutNoMethodSubtitle =>
      'Message us on WhatsApp and we’ll help you finish your order.';

  @override
  String checkoutNoMethodMessage(String package) {
    return 'Hi, I want to buy $package but I couldn’t pay.';
  }

  @override
  String get checkoutPackageGoneTitle => 'This package is no longer available';

  @override
  String get checkoutPackageGoneSubtitle =>
      'Pick another package from the store.';

  @override
  String get checkoutBadRequestTitle => 'We couldn’t open this package';

  @override
  String get checkoutBadRequestSubtitle =>
      'Go back to the package and pick it again.';

  @override
  String get checkoutBackToStore => 'Back to store';

  @override
  String get checkoutBackToPackage => 'Back to package';

  @override
  String get promoTitle => 'Have a promo code?';

  @override
  String get promoHint => 'Enter the code';

  @override
  String get promoApply => 'Apply';

  @override
  String get promoRemove => 'Remove';

  @override
  String get promoApplied => 'Code applied';

  @override
  String promoAppliedSemantics(String code) {
    return 'Promo code $code applied';
  }

  @override
  String get promoReducedByFloor =>
      'The discount is less than the code’s percentage because the price reached its minimum.';

  @override
  String get couponInvalid => 'This code isn’t valid.';

  @override
  String get couponExpired => 'This code has expired.';

  @override
  String get couponUsedUp =>
      'This code has been fully used. You can continue without it.';

  @override
  String get couponCustomerLimit =>
      'You’ve already used this code as many times as allowed. You can continue without it.';

  @override
  String get couponNotForPackage => 'This code doesn’t work with this package.';

  @override
  String get couponNotForPaymentMethod => 'This code doesn’t work with CliQ.';

  @override
  String get couponPackageOfferBetter =>
      'The package’s own discount saves you more, so we kept it.';

  @override
  String get couponNoSaving => 'This code doesn’t save anything at this price.';

  @override
  String get couponBelowMinimumPrice =>
      'The price is already at its minimum, so the code can’t take more off.';

  @override
  String get couponUnknown => 'We couldn’t use this code.';

  @override
  String get cliqAliasLabel => 'CliQ alias';

  @override
  String get cliqAmountLabel => 'Amount';

  @override
  String get cliqAmountHelper => 'Transfer the exact amount';

  @override
  String get cliqStepOpenBank =>
      'Open your bank app and choose a CliQ transfer';

  @override
  String cliqStepTransfer(String alias) {
    return 'Send the amount to $alias';
  }

  @override
  String get cliqStepComplete =>
      'After the transfer, come back here and tap Complete order';

  @override
  String get cliqDailyNote => 'There’s a daily limit on CliQ orders.';

  @override
  String get cliqGuideSemantics => 'How to pay with CliQ';

  @override
  String get payErrorTryLater =>
      'Payment isn’t available right now. Try again in a little while.';

  @override
  String get payErrorBadRequest =>
      'Something was wrong with the order details. Go back to the package and pick it again.';

  @override
  String get payErrorTitle => 'We couldn’t place the order';

  @override
  String get payErrorSupportMessage =>
      'Hi, I tried to pay in the app and it didn’t work.';

  @override
  String get orderPaymentCliq => 'CliQ';

  @override
  String get orderPaymentCard => 'Card';

  @override
  String get orderPaymentAgent => 'Via an agent';

  @override
  String get orderPaymentOther => 'Other method';

  @override
  String get installTitle => 'Installation';

  @override
  String get installNowTitle => 'Install your eSIM now';

  @override
  String get installNowSubtitle =>
      'Install it before you travel, while you’re online';

  @override
  String get installDelivered => 'We sent the eSIM on WhatsApp to';

  @override
  String get installQuick => 'Quick install';

  @override
  String get installQuickHint =>
      'Some phones don’t support quick install. Use the QR code below.';

  @override
  String get installQuickHintCompact =>
      'Some phones don’t support quick install. Use the QR code.';

  @override
  String get installShowQr => 'Show QR code';

  @override
  String get installOrScan => 'Or scan the code';

  @override
  String get installScanHint => 'Scan the code from another device';

  @override
  String get installSaveImage => 'Save image';

  @override
  String get installSteps => 'Install steps';

  @override
  String get installStepsSubtitle => 'Install it yourself in a few minutes';

  @override
  String get installInstalled => 'The eSIM is installed on your phone';

  @override
  String get installReinstallNote =>
      'If you delete the eSIM, you can install it again with the same code, on the same phone only.';

  @override
  String get installPreparingTitle => 'We’re preparing your eSIM';

  @override
  String get installPreparingSubtitle =>
      'The install details will show here on their own as soon as they’re ready.';

  @override
  String get installLateTitle => 'The install details are late';

  @override
  String get installLateSubtitle =>
      'This shouldn’t take so long. Message us on WhatsApp and we’ll send them to you.';

  @override
  String installLateSupportMessage(String orderNumber) {
    return 'Hi, my order $orderNumber is active but its install details (QR code) aren’t showing.';
  }

  @override
  String get installOpenFailed =>
      'We couldn’t open quick install. Use the QR code.';

  @override
  String get installSaveFailed => 'We couldn’t prepare the image. Try again.';

  @override
  String get installShareLink => 'Share install link';

  @override
  String get installShareFailed => 'We couldn’t open sharing. Try again.';

  @override
  String installShareMessage(String url) {
    return 'Jawroam eSIM install link: $url';
  }

  @override
  String get installQrSemantics => 'QR code to install the eSIM';

  @override
  String get orderPendingTitle => 'We received your order';

  @override
  String get orderPendingSubtitle =>
      'We’ll confirm your order as soon as we receive the transfer.';

  @override
  String get orderAwaitingConfirmation => 'Awaiting confirmation';

  @override
  String get orderTrack => 'Track order';

  @override
  String get orderNoEsim => 'Transferred and no eSIM yet?';

  @override
  String orderNoEsimMessage(String orderNumber) {
    return 'Hi, I made the transfer for order $orderNumber and haven’t received the eSIM.';
  }

  @override
  String get orderBackToStore => 'Back to store';

  @override
  String get orderLoadFailed => 'We couldn’t load the order details.';

  @override
  String orderWhatsAppChipSemantics(String phone) {
    return 'We’ll send the eSIM on WhatsApp to $phone';
  }

  @override
  String orderNumberSemantics(String orderNumber) {
    return 'Order number $orderNumber';
  }

  @override
  String get orderMethodRowLabel => 'Payment method';

  @override
  String get orderNumberLabel => 'Order number';

  @override
  String get orderSuccessTitle => 'Purchase complete';

  @override
  String get orderSuccessSubtitle =>
      'We sent you the eSIM and the install steps on WhatsApp';

  @override
  String get orderSuccessPreparingSubtitle =>
      'We’re preparing your eSIM, and we’ll send it to you on WhatsApp too';

  @override
  String get orderFailedGenericTitle => 'We couldn’t complete your order';

  @override
  String get orderCancelledTitle => 'Your order was cancelled';

  @override
  String get orderFailedTitle => 'We couldn’t prepare your eSIM';

  @override
  String get orderRejectedReason =>
      'We didn’t receive the transfer, so we cancelled the order. If you made the transfer, talk to us on WhatsApp.';

  @override
  String get orderCancelledReason =>
      'The order was cancelled. If you have any questions, talk to us on WhatsApp.';

  @override
  String get orderFailedReason =>
      'Something went wrong while we prepared your eSIM. If you paid, talk to us on WhatsApp and we’ll sort it out.';

  @override
  String get orderFailedGenericReason =>
      'If you have any questions about the order, talk to us on WhatsApp.';

  @override
  String get orderSupportTitle => 'A problem with this order?';

  @override
  String get orderSupportSubtitle =>
      'We’ll send the order number with your message';

  @override
  String orderSupportMessage(String orderNumber) {
    return 'Hi, I have a question about order $orderNumber.';
  }

  @override
  String get orderActionEsimDetails => 'eSIM details';

  @override
  String get orderActionCompletePayment => 'Complete payment';

  @override
  String get orderPriceUnknown => '—';

  @override
  String usageUsedOf(String used, String total) {
    return '$used used of $total';
  }

  @override
  String usageUsed(String used) {
    return '$used used in total';
  }

  @override
  String usageLeft(String remaining) {
    return '$remaining left';
  }

  @override
  String get usageUnavailable => 'Usage not available yet';

  @override
  String usageLastUpdated(String time) {
    return 'Last updated: $time';
  }

  @override
  String get relativeJustNow => 'just now';

  @override
  String relativeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String relativeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String get esimsTitle => 'My orders';

  @override
  String get esimsEmptyTitle => 'No orders yet';

  @override
  String get esimsEmptySubtitle =>
      'Once you buy an eSIM, your order shows up here';

  @override
  String get esimsBrowsePlans => 'Browse plans';

  @override
  String get esimsLoadMoreFailed => 'We couldn’t load more orders';

  @override
  String get esimsRefreshFailed =>
      'We couldn’t refresh your orders. Try again in a bit';

  @override
  String get orderDetailsTitle => 'Order details';

  @override
  String get orderProcessingMessage =>
      'We got your payment and we’re preparing your eSIM. We’ll send it on WhatsApp as soon as it’s ready';

  @override
  String get orderAwaitingPaymentMessage =>
      'Send the amount with CliQ and we’ll confirm your order as soon as the transfer arrives';

  @override
  String get orderHidePaymentDetails => 'Hide payment details';

  @override
  String get orderCliqDetailsTitle => 'Transfer details';

  @override
  String orderCouponChipSemantics(String code) {
    return 'Promo code $code';
  }

  @override
  String get installStepsWatchVideo => 'Watch the video';

  @override
  String get installStepsEmptyTitle => 'No install steps yet';

  @override
  String get installStepsEmptySubtitle =>
      'Our team can walk you through installing your eSIM on WhatsApp';

  @override
  String get installStepsSupportMessage => 'Hi, I need help installing my eSIM';

  @override
  String get installStepsBrandTitle => 'What\'s your phone brand?';

  @override
  String get installStepsBrandNotListed => 'My brand isn\'t listed';

  @override
  String get installStepsImage => 'Step image';

  @override
  String get installStepsImageZoomHint => 'Tap to enlarge the image';

  @override
  String get installStepsImageError => 'Couldn\'t load the image';

  @override
  String get installStepsImageRetry => 'Tap to try again';

  @override
  String get installStepsImageClose => 'Close';

  @override
  String orderExpiredOn(String date) {
    return 'Plan ended on $date';
  }

  @override
  String get orderTopUp => 'Top up this eSIM';

  @override
  String orderTopUpMessage(
    String destination,
    String plan,
    String orderNumber,
  ) {
    return 'Hi, I’d like to top up my $destination eSIM, $plan plan, order $orderNumber.';
  }

  @override
  String get orderBuyNewPlan => 'Buy a new plan';

  @override
  String get profileTitle => 'Account';

  @override
  String get profileEditAccount => 'Edit account';

  @override
  String get profileAddEmail => 'Add email';

  @override
  String get profileMenuOrders => 'My orders';

  @override
  String get profileMenuLanguage => 'Language';

  @override
  String get profileMenuChangePassword => 'Change password';

  @override
  String get profileMenuNotifications => 'Notifications';

  @override
  String get profileMenuHelp => 'Help';

  @override
  String get profileMenuPaymentMethods => 'Saved payment methods';

  @override
  String get languageNameArabic => 'العربية';

  @override
  String get languageNameEnglish => 'English';

  @override
  String get profileLogout => 'Log out';

  @override
  String get profileLogoutConfirmTitle => 'Log out?';

  @override
  String get profileLogoutConfirmMessage =>
      'You\'ll need to log in again to see your orders.';

  @override
  String get profileDeleteAccount => 'Delete account';

  @override
  String get pushAskTitle => 'Want us to tell you when your eSIM is ready?';

  @override
  String get pushAskBody =>
      'We’ll send you a notification when your eSIM is ready, or if anything changes with your order.';

  @override
  String get pushAskYes => 'Yes, notify me';

  @override
  String get pushAskNotNow => 'Not now';

  @override
  String get pushStateOn => 'On';

  @override
  String get pushStateOff => 'Off';

  @override
  String get pushBannerMessage => 'Get notified the moment your eSIM is ready';

  @override
  String get pushBannerAction => 'Turn on';

  @override
  String get pushBannerDismiss => 'Dismiss';

  @override
  String get pushChannelOrders => 'Orders';

  @override
  String get pushChannelOrdersDescription =>
      'When your eSIM is ready or your order changes';

  @override
  String get pushChannelUsage => 'Usage';

  @override
  String get pushChannelUsageDescription => 'When your data is running low';

  @override
  String profileVersion(String version) {
    return 'Jawroam • Version $version';
  }

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmMessage =>
      'Your account will be deleted and can\'t be restored. Your past orders stay on record.';

  @override
  String get deleteAccountContinue => 'Continue';

  @override
  String get deleteAccountPasswordTitle => 'Enter your password';

  @override
  String get deleteAccountPasswordMessage =>
      'To make sure it\'s you, enter your current password.';

  @override
  String get deleteAccountPasswordLabel => 'Current password';

  @override
  String get deleteAccountWrongPassword => 'Wrong password';

  @override
  String deleteAccountLocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes',
      one: '1 minute',
    );
    return 'Too many attempts. Try again in $_temp0';
  }

  @override
  String get deleteAccountOpenOrders =>
      'You can\'t delete your account while an order isn\'t finished. Wait until it\'s done or cancelled, or contact us on WhatsApp.';

  @override
  String get deleteAccountFailed =>
      'We couldn\'t delete your account right now. Please try again shortly.';

  @override
  String get deleteAccountSubmit => 'Delete my account';

  @override
  String get deleteAccountDeleting => 'Deleting…';

  @override
  String get deleteAccountDone => 'Your account was deleted';

  @override
  String get editAccountTitle => 'Edit account';

  @override
  String get editAccountNameInvalid => 'Your name must be 2 to 100 characters';

  @override
  String get editAccountPhoneHelper =>
      'Your eSIM is sent to this number on WhatsApp. It can\'t be changed.';

  @override
  String get editAccountPhoneSupportLead => 'For help, contact us on';

  @override
  String get editAccountPhoneSupportLink => 'WhatsApp';

  @override
  String get editAccountPhoneSupportMessage =>
      'Hi, I\'d like to change the phone number on my account';

  @override
  String get editAccountSave => 'Save changes';

  @override
  String get editAccountSaving => 'Saving…';

  @override
  String get editAccountSaved => 'Changes saved';

  @override
  String get editAccountFailed =>
      'We couldn\'t save your changes. Please try again shortly.';

  @override
  String get confirmPasswordTitle => 'Confirm your password';

  @override
  String get confirmPasswordMessage =>
      'To change your email, enter your current password.';

  @override
  String get confirmPasswordAddEmailMessage =>
      'To add your email, enter your current password.';

  @override
  String get confirmPasswordRemoveEmailMessage =>
      'Your email will be removed from your account. To confirm, enter your current password.';

  @override
  String get confirmPasswordAction => 'Confirm';

  @override
  String get changePasswordCurrentLabel => 'Current password';

  @override
  String get changePasswordWrongCurrent => 'Your current password is wrong';

  @override
  String get changePasswordUnchanged =>
      'Your new password must be different from the current one';

  @override
  String get changePasswordFailed =>
      'We couldn\'t change your password. Please try again shortly.';

  @override
  String get changePasswordDoneTitle => 'Password updated!';

  @override
  String get changePasswordDoneMessage =>
      'Use your new password the next time you log in. You\'re still signed in on this device, and we\'ve signed you out everywhere else.';

  @override
  String get changePasswordBackToAccount => 'Back to account';

  @override
  String get helpSearchHint => 'Search your question...';

  @override
  String get helpGuidesTitle => 'Install guides';

  @override
  String get helpGuideIphone => 'Install on iPhone';

  @override
  String get helpGuideAndroid => 'Install on Android';

  @override
  String get helpGuideSubtitle => 'Step by step';

  @override
  String get helpFaqTitle => 'FAQ';

  @override
  String get helpFaqEmptyTitle => 'No matching questions';

  @override
  String get helpFaqEmptySubtitle =>
      'Try another word, or message us on WhatsApp.';

  @override
  String get faqGroupBeforeBuying => 'Before you buy';

  @override
  String get faqGroupInstall => 'Install and activation';

  @override
  String get faqGroupUsage => 'Using your eSIM';

  @override
  String get faqGroupPayment => 'Payment and refunds';

  @override
  String get faqWhatIsEsimQ => 'What is an eSIM?';

  @override
  String get faqWhatIsEsimA =>
      'A digital SIM that installs on your phone, with no plastic card. Buy a package in the app and we send the eSIM to you on WhatsApp to install.';

  @override
  String get faqDeviceSupportQ => 'How do I know if my phone supports eSIM?';

  @override
  String get faqDeviceSupportA =>
      'Dial *#06#: if you see an EID number, your phone supports it. Not sure? Message us on WhatsApp.';

  @override
  String get faqCallsQ => 'Does the eSIM come with a number and calls?';

  @override
  String get faqCallsA =>
      'Our packages are data packages. Your own number stays on your regular SIM, and you can call and message with apps like WhatsApp.';

  @override
  String get faqWhenInstallQ => 'When should I install the eSIM?';

  @override
  String get faqWhenInstallA =>
      'Install it before you travel, on a stable Wi-Fi connection. A package\'s days start either at install or on first use, depending on the package.';

  @override
  String get faqNoInternetQ => 'I installed the eSIM but have no internet';

  @override
  String get faqNoInternetA =>
      'Make sure the Jawroam eSIM is selected for mobile data and that Data Roaming is on for it. Still not working? Message us on WhatsApp.';

  @override
  String get faqRoamingQ => 'How do I turn on data roaming?';

  @override
  String get faqRoamingA =>
      'In Settings, open Mobile data (or Network), choose the Jawroam eSIM and turn on Data Roaming.';

  @override
  String get faqUsageQ => 'How do I see how much data I have left?';

  @override
  String get faqUsageA =>
      'Open the eSIM from the My eSIMs tab to see how much you\'ve used and how much is left.';

  @override
  String get faqRanOutQ => 'My package ran out. What now?';

  @override
  String get faqRanOutA =>
      'If your eSIM can be topped up, tap “Top up this eSIM” on its page and we’ll top it up for you on WhatsApp. Otherwise, buy a new package for the same destination in the Store.';

  @override
  String get faqMultiCountryQ => 'Can I use the eSIM in more than one country?';

  @override
  String get faqMultiCountryA =>
      'A country package works in that country only. Regional and global packages work in every country they cover.';

  @override
  String get faqPaymentMethodsQ => 'Which payment methods can I use?';

  @override
  String get faqPaymentMethodsA =>
      'The checkout page shows the methods you can use, including a CliQ transfer from your banking app.';

  @override
  String get faqCliqQ => 'How do I pay with CliQ?';

  @override
  String get faqCliqA =>
      'Choose CliQ at checkout to see the alias and amount. Transfer from your banking app; once the transfer reaches us we confirm your order and send the eSIM on WhatsApp. There’s a daily limit on CliQ orders.';

  @override
  String get faqRefundQ => 'Can I get a refund?';

  @override
  String get faqRefundA =>
      'Refunds are covered in the Terms and Conditions. If something\'s wrong with your order, message us on WhatsApp and we\'ll help.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsMarkAllRead => 'Mark all as read';

  @override
  String get notificationsTabAll => 'All';

  @override
  String get notificationsTabUnread => 'Unread';

  @override
  String notificationsTabUnreadCount(String count) {
    return 'Unread ($count)';
  }

  @override
  String get notificationsGroupToday => 'Today';

  @override
  String get notificationsGroupYesterday => 'Yesterday';

  @override
  String get notificationsGroupEarlier => 'Earlier';

  @override
  String get relativeYesterday => 'Yesterday';

  @override
  String relativeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get notificationsEmptyTitle => 'No notifications yet';

  @override
  String get notificationsEmptySubtitle =>
      'We’ll tell you here when your eSIM is ready or something changes with your order.';

  @override
  String get notificationsUnreadEmptyTitle => 'No new notifications';

  @override
  String get notificationsUnreadEmptySubtitle => 'You’ve read them all.';

  @override
  String get notificationsRefreshFailed =>
      'We couldn’t refresh your notifications. Try again in a bit';

  @override
  String get notificationsLoadMoreFailed =>
      'We couldn’t load more notifications';

  @override
  String get notificationsMarkAllFailed =>
      'We couldn’t mark them all as read. Try again';

  @override
  String notificationsBellLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notifications, $count unread',
      one: 'Notifications, 1 unread',
      zero: 'Notifications',
    );
    return '$_temp0';
  }

  @override
  String get notificationUnreadLabel => 'Unread';

  @override
  String get checkoutOpenOrderTitle => 'You have an open CliQ order today';

  @override
  String get checkoutOpenOrderAwaiting =>
      'Not transferred yet? Open your order for the transfer details.';

  @override
  String get checkoutOpenOrderProcessing =>
      'We got your transfer and we’re preparing your eSIM. Open your order to follow it.';

  @override
  String get checkoutOpenOrderAction => 'Open the order';

  @override
  String get orderCliqMissingTitle => 'We couldn’t show the transfer details';

  @override
  String get orderCliqMissingMessage =>
      'Your order is saved, but its CliQ payment details didn’t reach the app. Don’t transfer yet. Message us on WhatsApp and we’ll send them to you.';

  @override
  String orderCliqMissingSupportMessage(String orderNumber) {
    return 'Hi, my order $orderNumber doesn’t show the CliQ transfer details.';
  }

  @override
  String get profileLoggingOut => 'Logging you out…';

  @override
  String get notFoundTitle => 'We couldn’t find this page';

  @override
  String get notFoundMessage =>
      'The link is wrong or out of date. Taking you to the store.';

  @override
  String get refreshFailed =>
      'We couldn’t refresh this page. Try again in a bit';
}
