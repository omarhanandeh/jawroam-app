// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'جوروم';

  @override
  String get currencyJod => 'د.أ';

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'متبقي $count يوم على انتهاء الباقة',
      few: 'متبقي $count أيام على انتهاء الباقة',
      two: 'متبقي يومين على انتهاء الباقة',
      one: 'متبقي يوم واحد على انتهاء الباقة',
      zero: 'انتهت مدة الباقة',
    );
    return '$_temp0';
  }

  @override
  String get dataUnlimited => 'غير محدودة';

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
      other: '$count يوم',
      few: '$count أيام',
      two: 'يومين',
      one: 'يوم واحد',
    );
    return '$_temp0';
  }

  @override
  String get tabStore => 'المتجر';

  @override
  String get tabEsims => 'شرائحي';

  @override
  String get tabAccount => 'حسابي';

  @override
  String get sessionExpiredMessage => 'انتهت جلستك. سجّل دخولك مرة ثانية.';

  @override
  String get buttonLoading => 'جاري الإرسال...';

  @override
  String get ctaTotal => 'الإجمالي';

  @override
  String get passwordShow => 'إظهار كلمة السر';

  @override
  String get passwordHide => 'إخفاء كلمة السر';

  @override
  String get searchClear => 'مسح البحث';

  @override
  String get actionCancel => 'إلغاء';

  @override
  String get actionRetry => 'جرّب مرة ثانية';

  @override
  String get actionLogin => 'تسجيل الدخول';

  @override
  String get loadingLabel => 'جاري التحميل';

  @override
  String get errorOfflineTitle => 'ما في اتصال بالإنترنت';

  @override
  String get errorOfflineMessage => 'تأكد من اتصالك بالإنترنت وجرّب مرة ثانية';

  @override
  String get errorGenericTitle => 'صار خطأ';

  @override
  String get errorGenericMessage =>
      'ما قدرنا نكمّل طلبك، جرّب مرة ثانية بعد شوي';

  @override
  String get guestPromptTitle => 'سجّل دخولك';

  @override
  String get guestPromptSubtitle =>
      'سجّل دخولك عشان تشوف شرائحك وطلباتك وتدير حسابك';

  @override
  String get orderStatusAwaitingPayment => 'بانتظار الدفع';

  @override
  String get orderStatusProcessing => 'قيد التجهيز';

  @override
  String get orderStatusReady => 'جاهزة للتثبيت';

  @override
  String get orderStatusActive => 'نشطة';

  @override
  String get orderStatusExpired => 'منتهية';

  @override
  String get orderStatusCancelled => 'ملغاة';

  @override
  String get orderStatusFailed => 'فشلت';

  @override
  String get whatsappFabLabel => 'تواصل معنا على واتساب';

  @override
  String get whatsappCardTitle => 'تواصل معنا على واتساب';

  @override
  String get whatsappCardSubtitle => 'فريقنا جاهز يساعدك 24/7';

  @override
  String get whatsappCardAction => 'ابدأ المحادثة';

  @override
  String get whatsappContactUs => 'تواصل معنا';

  @override
  String get whatsappOpenFailed => 'ما قدرنا نفتح واتساب';

  @override
  String get splashTagline => 'إنترنت معك وين ما تسافر';

  @override
  String get updateRequiredTitle => 'لازم تحدّث التطبيق';

  @override
  String get updateRequiredSubtitle =>
      'هالنسخة ما عادت شغّالة. حدّث جوروم من المتجر عشان تكمّل.';

  @override
  String get updateRequiredAction => 'حدّث التطبيق';

  @override
  String get updateRequiredStoreFailed =>
      'ما قدرنا نفتح المتجر. حدّث التطبيق من المتجر مباشرة.';

  @override
  String get priceFrom => 'من';

  @override
  String destinationCountriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دولة',
      few: '$count دول',
      two: 'دولتين',
      one: 'دولة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get destinationPopularBadge => 'الأكثر طلباً';

  @override
  String destinationRowLabel(String name, String price) {
    return '$name، من $price';
  }

  @override
  String flagStackMoreLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'و$count دولة أخرى',
      few: 'و$count دول أخرى',
      two: 'ودولتين أخريين',
      one: 'ودولة أخرى',
    );
    return '$_temp0';
  }

  @override
  String get linkOpenFailed => 'ما قدرنا نفتح الرابط';

  @override
  String promoCarouselSlideLabel(String title, int index, int count) {
    return '$title، $index من $count';
  }

  @override
  String get compatSupported => 'جهازك بيدعم eSIM';

  @override
  String compatSupportedDevice(String device) {
    return 'جهازك $device بيدعم eSIM';
  }

  @override
  String get compatUnknown => 'هل جهازك بيدعم eSIM؟';

  @override
  String get compatUnsupported => 'جهازك ما بيدعم eSIM';

  @override
  String compatUnsupportedDevice(String device) {
    return 'جهازك $device ما بيدعم eSIM';
  }

  @override
  String get compatCheck => 'افحص';

  @override
  String get compatCheckAnother => 'فحص جهاز آخر';

  @override
  String get storeSearchHint => 'وين بدك شريحة eSIM؟';

  @override
  String get storeTabCountries => 'دول';

  @override
  String get storeTabRegions => 'مناطق';

  @override
  String get storeTabGlobal => 'عالمية';

  @override
  String get storeMostPopular => 'الأكثر طلباً';

  @override
  String get storeFeaturedRegions => 'وجهات مميزة';

  @override
  String storeShowAllCountries(String count) {
    return 'عرض كل الدول ($count)';
  }

  @override
  String get storeListEmpty => 'ما في وجهات هون حالياً';

  @override
  String get storeDestinationsFailed => 'ما قدرنا نحمّل الوجهات';

  @override
  String get allDestinationsTitle => 'كل الوجهات';

  @override
  String get allDestinationsSearchHint => 'ابحث عن وجهة...';

  @override
  String allDestinationsRegionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count منطقة',
      few: '$count مناطق',
      two: 'منطقتين',
      one: 'منطقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String allDestinationsGlobalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count باقة عالمية',
      few: '$count باقات عالمية',
      two: 'باقتين عالميتين',
      one: 'باقة عالمية واحدة',
    );
    return '$_temp0';
  }

  @override
  String get allDestinationsNoResults => 'ما لقينا نتيجة';

  @override
  String get allDestinationsNoResultsHint => 'جرّب تبحث بتاب ثاني';

  @override
  String heroStripCountries(String countries) {
    return '$countries بشريحة وحدة';
  }

  @override
  String heroStripOperatorsLabel(String operators) {
    return 'الشبكات: $operators';
  }

  @override
  String get heroChipStartsOnFirstUse => 'تبدأ عند أول استخدام';

  @override
  String get packageCardUnlimited => 'غير محدودة ∞';

  @override
  String packageCardValidity(String days) {
    return 'صالحة $days';
  }

  @override
  String packageCardCap(String data) {
    return '$data بسرعة عالية';
  }

  @override
  String packageCardCapDaily(String data) {
    return '$data بسرعة عالية يومياً';
  }

  @override
  String packageCardCapThen(String cap, String speed) {
    return '$cap، بعدها $speed';
  }

  @override
  String get bestValueBadge => 'أفضل قيمة';

  @override
  String get durationChipAll => 'الكل';

  @override
  String packageOffersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count باقة',
      few: '$count باقات',
      two: 'باقتين',
      one: 'باقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String durationChipLabel(String duration, String plans) {
    return '$duration، $plans';
  }

  @override
  String get packagesTabData => 'باقات البيانات';

  @override
  String get packagesTabUnlimited => 'غير محدودة';

  @override
  String packagesContinue(String price) {
    return 'متابعة • $price';
  }

  @override
  String get packagesEmpty => 'ما في باقات لهاي الوجهة حالياً';

  @override
  String coveringRegionsTitle(String country) {
    return 'باقات إقليمية بتشمل $country';
  }

  @override
  String get packagesFeatureQr => 'تثبيت بـ QR';

  @override
  String get packagesFeatureSupport => 'دعم واتساب 24/7';

  @override
  String get packagesFeatureArrival => 'تفعيل أول ما توصل';

  @override
  String coveredCountriesTitle(int count) {
    return 'الدول المشمولة ($count)';
  }

  @override
  String get coveredCountriesSearchHint => 'دوّر على دولة';

  @override
  String get coveredCountriesNoResults => 'ما لقينا دولة بهالاسم';

  @override
  String get coveredCountriesNote =>
      'الشريحة بتتحوّل على شبكة الدولة تلقائياً لما تنتقل بين الدول';

  @override
  String get deviceCheckTitle => 'فحص توافق الجهاز';

  @override
  String get deviceCheckSubtitle => 'تأكد إنه الجهاز بيدعم eSIM قبل ما تشتري';

  @override
  String get deviceCheckCurrentDevice => 'جهازك الحالي';

  @override
  String get deviceCheckThisPhone => 'موبايلك';

  @override
  String get deviceCheckChecking => 'بنفحص جهازك';

  @override
  String get deviceCheckBadgeSupported => 'بيدعم eSIM';

  @override
  String get deviceCheckBadgeUnsupported => 'ما بيدعم eSIM';

  @override
  String get deviceCheckWhy => 'ليش؟';

  @override
  String get deviceCheckUnknownTitle => 'ما قدرنا نتأكد من جهازك';

  @override
  String deviceCheckUnknownBody(String code) {
    return 'دوّر على موديل جهازك بالقائمة، أو اطلب $code من تطبيق الاتصال: إذا طلع رقم EID فجهازك بيدعم eSIM.';
  }

  @override
  String get deviceCheckFindMyPhone => 'دوّر على جهازك';

  @override
  String get deviceCheckSearchHint => 'ابحث عن موديل الجهاز، مثلاً Galaxy S23';

  @override
  String get deviceCheckAllBrands => 'الكل';

  @override
  String deviceCheckPopularCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز شائع',
      few: '$count أجهزة شائعة',
      two: 'جهازين شائعين',
      one: 'جهاز شائع واحد',
    );
    return '$_temp0';
  }

  @override
  String deviceCheckDevicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز',
      few: '$count أجهزة',
      two: 'جهازين',
      one: 'جهاز واحد',
    );
    return '$_temp0';
  }

  @override
  String get deviceCheckShowAll => 'عرض الكل';

  @override
  String get deviceCheckYourDevice => 'جهازك';

  @override
  String get deviceCheckRowVaries => 'حسب بلد الشراء';

  @override
  String get deviceCheckRowUnsupported => 'ما بيدعم eSIM';

  @override
  String get deviceCheckRowSupportedSemantics => 'بيدعم eSIM';

  @override
  String get deviceCheckNoResultsTitle => 'ما لقينا هالموديل';

  @override
  String get deviceCheckNoResultsSubtitle =>
      'جرّب كلمات أبسط، أو افحص جهازك بكود الاتصال تحت.';

  @override
  String get deviceCheckShowAllDevices => 'عرض كل الأجهزة';

  @override
  String get deviceCheckTipTitle => 'طريقة أكيدة للفحص';

  @override
  String deviceCheckTipBody(String code) {
    return 'اطلب $code من تطبيق الاتصال، إذا ظهر رقم EID فجهازك بيدعم eSIM';
  }

  @override
  String get deviceCheckSupportMessage =>
      'مرحبا، بدي أتأكد إذا جهازي بيدعم eSIM.';

  @override
  String deviceSheetSupportedTitle(String device) {
    return '$device بيدعم eSIM';
  }

  @override
  String get deviceSheetSupportedSubtitle =>
      'تقدر تشتري وتثبّت شريحتك بدون مشاكل';

  @override
  String get deviceSheetSupportedTip =>
      'خلّي الجهاز متصل بالإنترنت وقت التثبيت';

  @override
  String get deviceSheetBrowsePackages => 'تصفّح الباقات';

  @override
  String get deviceSheetCheckAnother => 'فحص جهاز ثاني';

  @override
  String deviceSheetUnsupportedTitle(String device) {
    return '$device ما بيدعم eSIM';
  }

  @override
  String get deviceSheetUnsupportedSubtitle =>
      'للأسف هالجهاز ما فيه خاصية الشريحة الإلكترونية';

  @override
  String get deviceSheetUnsupportedTip =>
      'إذا عندك جهاز ثاني بيدعم eSIM، بتقدر تشتري الشريحة وتثبتها عليه';

  @override
  String deviceSheetVariesTitle(String device) {
    return '$device: حسب النسخة';
  }

  @override
  String get deviceSheetVariesSubtitle =>
      'في نسخ من هالجهاز بتدعم eSIM ونسخ ما بتدعم';

  @override
  String deviceSheetVariesTipDial(String code) {
    return 'اطلب $code من تطبيق الاتصال، إذا طلع رقم EID فجهازك بيدعم eSIM';
  }

  @override
  String get deviceSheetVariesTipApp =>
      'أو افتح تطبيق جوروم على نفس الجهاز وبنفحصه تلقائياً';

  @override
  String get webViewErrorTitle => 'ما قدرنا نفتح الصفحة';

  @override
  String get phoneHint => '7X XXX XXXX';

  @override
  String get phoneCountryJordan => 'الأردن +962';

  @override
  String get phoneVerified => 'موثّق';

  @override
  String get phoneInvalid => 'دخّل رقم موبايل أردني صحيح، مثل 79 123 4567';

  @override
  String get phoneRequired => 'اكتب رقم موبايلك';

  @override
  String get passwordRequired => 'اكتب كلمة السر';

  @override
  String get passwordNewRequired => 'اكتب كلمة السر الجديدة';

  @override
  String get passwordCurrentRequired => 'اكتب كلمة السر الحالية';

  @override
  String get passwordTooWeak =>
      'كلمة السر لازم تكون 8 أحرف على الأقل وفيها رقم';

  @override
  String get passwordConfirmRequired => 'اكتب كلمة السر مرة ثانية للتأكيد';

  @override
  String get registerNameRequired => 'اكتب اسمك الكامل';

  @override
  String get registerNameTooShort => 'الاسم لازم يكون حرفين على الأقل';

  @override
  String get registerNameTooLong => 'الاسم طويل، خلّيه 100 حرف أو أقل';

  @override
  String get registerTermsRequired =>
      'لازم توافق على الشروط والأحكام عشان تكمّل';

  @override
  String get verifyCodeIncomplete => 'دخّل الرمز كامل، 6 أرقام';

  @override
  String get passwordHint => '8 أحرف على الأقل';

  @override
  String get passwordStrengthWeak => 'ضعيفة';

  @override
  String get passwordStrengthMedium => 'متوسطة';

  @override
  String get passwordStrengthStrong => 'قوية';

  @override
  String get passwordStrengthWeakTip =>
      'زيد أرقام وأحرف كبيرة ورموز عشان تصير أقوى';

  @override
  String get passwordStrengthMediumTip => 'مقبولة، والرموز بتخليها أقوى';

  @override
  String get passwordStrengthStrongTip => 'ممتاز، كلمة سر قوية';

  @override
  String passwordStrengthLabel(String level) {
    return 'قوة كلمة السر: $level';
  }

  @override
  String get passwordsMatch => 'كلمتين السر متطابقات';

  @override
  String get passwordsDontMatch => 'كلمتين السر مش متطابقات';

  @override
  String get passwordRulesTitle => 'شروط كلمة السر:';

  @override
  String get passwordRuleLengthNumber => '8 أحرف على الأقل وفيها رقم';

  @override
  String get loginTitle => 'أهلاً فيك من جديد';

  @override
  String get loginSubtitle => 'سجّل دخولك عشان توصل لشرائحك';

  @override
  String get phoneLabel => 'رقم الهاتف';

  @override
  String get passwordLabel => 'كلمة السر';

  @override
  String get loginForgotPassword => 'نسيت كلمة السر؟';

  @override
  String get loginNoAccount => 'ما عندك حساب؟';

  @override
  String get loginCreateAccount => 'أنشئ حساب جديد';

  @override
  String get loginTermsPrefix => 'بتسجيلك بتوافق على ';

  @override
  String get loginTermsAnd => ' و';

  @override
  String get legalTerms => 'الشروط';

  @override
  String get legalPrivacy => 'سياسة الخصوصية';

  @override
  String get loginInvalidCredentials => 'رقم الهاتف أو كلمة السر غلط';

  @override
  String loginLocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة',
      few: '$minutes دقايق',
      two: 'دقيقتين',
      one: 'دقيقة',
    );
    return 'حاولت كثير. جرّب كمان $_temp0';
  }

  @override
  String get loginSuspendedFallback => 'حسابك موقوف. تواصل معنا على واتساب.';

  @override
  String get languageSwitchLabel => 'English';

  @override
  String get registerTitle => 'أنشئ حسابك';

  @override
  String get registerSubtitle => 'خطوة وحدة وبتكون جاهز لرحلتك الجاية';

  @override
  String get registerNameLabel => 'الاسم الكامل';

  @override
  String get registerNameHint => 'مثلاً: عمر أحمد';

  @override
  String get registerEmailLabel => 'البريد الإلكتروني';

  @override
  String get fieldOptional => 'اختياري';

  @override
  String get registerEmailHint => 'name@example.com';

  @override
  String get registerEmailInvalid => 'الإيميل مش صحيح';

  @override
  String get registerPhoneHelper => 'على هالرقم بتوصلك الشريحة عبر واتساب';

  @override
  String get registerConfirmLabel => 'تأكيد كلمة السر';

  @override
  String get registerConfirmHint => 'اكتب كلمة السر مرة ثانية';

  @override
  String get registerTermsPrefix => 'بوافق على ';

  @override
  String get registerTermsLink => 'الشروط والأحكام';

  @override
  String get registerTermsAnd => ' و';

  @override
  String get registerAcceptTermsLabel =>
      'الموافقة على الشروط والأحكام وسياسة الخصوصية';

  @override
  String get registerSubmit => 'إنشاء حساب';

  @override
  String get registerHaveAccount => 'عندك حساب؟';

  @override
  String get registerLoginLink => 'سجّل دخولك';

  @override
  String get registerPhoneTaken => 'عندك حساب بهالرقم';

  @override
  String get registerPhoneTakenLogin => 'سجّل دخول';

  @override
  String get accountNotFoundCreate => 'أنشئ حساب';

  @override
  String get accountNotFoundFallback => 'ما لقينا حساب بهالرقم';

  @override
  String get registerEmailTaken => 'هالإيميل مستخدم بحساب ثاني';

  @override
  String get otpFieldLabel => 'رمز التحقق';

  @override
  String get otpResendIn => 'إعادة الإرسال بعد ';

  @override
  String otpResendInLabel(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds ثانية',
      few: '$seconds ثواني',
      two: 'ثانيتين',
      one: 'ثانية',
    );
    return 'تقدر تعيد الإرسال بعد $_temp0';
  }

  @override
  String get otpResend => 'أرسل مرة ثانية';

  @override
  String get otpSendBySms => 'أرسل عبر SMS بدل واتساب';

  @override
  String get otpSheetTitle => 'كيف بدك يوصلك رمز التحقق؟';

  @override
  String get otpSheetEditPhone => 'تعديل';

  @override
  String get otpSheetEditPhoneLabel => 'تعديل رقم الهاتف';

  @override
  String get otpChannelWhatsapp => 'واتساب';

  @override
  String get otpChannelWhatsappHint => 'بيوصلك حتى لو كنت برا الأردن';

  @override
  String get otpChannelSms => 'رسالة نصية SMS';

  @override
  String get otpChannelSmsHint => 'بتوصلك على رقمك مباشرة';

  @override
  String get otpChannelRecommended => 'مُستحسن';

  @override
  String get otpSendCode => 'أرسل الرمز';

  @override
  String otpSendBlocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة',
      few: '$minutes دقايق',
      two: 'دقيقتين',
      one: 'دقيقة',
    );
    return 'طلبت رموز كثير، جرّب بعد $_temp0';
  }

  @override
  String otpSendCooldown(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds ثانية',
      few: '$seconds ثواني',
      two: 'ثانيتين',
      one: 'ثانية',
    );
    return 'استنى شوي، بتقدر تطلب رمز جديد بعد $_temp0';
  }

  @override
  String get otpSendFailed => 'ما قدرنا نبعتلك الرمز، جرّب كمان مرة';

  @override
  String get otpSentBySms => 'واتساب مش متاح لهالرقم، بعتنالك الرمز SMS';

  @override
  String get verifyTitle => 'أدخل رمز التحقق';

  @override
  String get verifySentWhatsapp => 'بعتنالك رمز من 6 أرقام على واتساب';

  @override
  String get verifySentSms => 'بعتنالك رمز من 6 أرقام برسالة SMS';

  @override
  String get verifyConfirm => 'تأكيد';

  @override
  String verifyInvalidAttempts(int attempts) {
    String _temp0 = intl.Intl.pluralLogic(
      attempts,
      locale: localeName,
      other: '$attempts محاولة',
      few: '$attempts محاولات',
      two: 'محاولتين',
      one: 'محاولة وحدة',
    );
    return 'الرمز غلط، ضايلك $_temp0';
  }

  @override
  String get verifyInvalid => 'الرمز غلط، جرّب مرة ثانية';

  @override
  String get verifyExpired => 'خلص وقت الرمز. اطلب رمز جديد';

  @override
  String get verifyMaxAttempts => 'غلطت بالرمز كثير. اطلب رمز جديد';

  @override
  String get verifyCodeGone => 'ما في رمز فعّال لهالرقم. اطلب رمز جديد';

  @override
  String get verifyResent => 'بعتنالك رمز جديد';

  @override
  String get verifyStartAgain => 'عبّي بياناتك مرة ثانية لو سمحت';

  @override
  String get whatsappHelpTitle => 'محتاج مساعدة؟';

  @override
  String get whatsappHelpSubtitle => 'فريقنا متاح 24/7 على واتساب';

  @override
  String get forgotTitle => 'نسيت كلمة السر؟';

  @override
  String get forgotSubtitle => 'دخّل رقم هاتفك وبنبعتلك رمز تحقق';

  @override
  String get forgotContinue => 'متابعة';

  @override
  String get forgotBackToLogin => 'رجوع لتسجيل الدخول';

  @override
  String get resetTitle => 'كلمة سر جديدة';

  @override
  String get resetSubtitle => 'اختار كلمة سر قوية ما استخدمتها قبل';

  @override
  String get resetPasswordLabel => 'كلمة السر الجديدة';

  @override
  String get resetSave => 'حفظ كلمة السر';

  @override
  String get resetSaved => 'انحفظت كلمة السر الجديدة';

  @override
  String get resetTokenGone => 'خلصت مهلة تغيير كلمة السر، اطلب رمز جديد';

  @override
  String get resetStartAgain => 'اطلب رمز تحقق جديد عشان تغيّر كلمة السر';

  @override
  String get legalTermsTitle => 'الشروط والأحكام';

  @override
  String get copyAction => 'نسخ';

  @override
  String get copiedShort => 'انتسخ';

  @override
  String get copiedToast => 'تم النسخ';

  @override
  String copyValueSemantics(String label, String value) {
    return '$label: $value، اكبس للنسخ';
  }

  @override
  String get checkoutDeviceUnsupportedHint =>
      'تأكد إنك بتشتري لجهاز ثاني بيدعم eSIM';

  @override
  String get checkoutDeviceUnknownHint =>
      'تأكد إن الجهاز اللي رح تركّب عليه الشريحة بيدعم eSIM';

  @override
  String get checkoutEsimConfirm => 'جهازي بيدعم eSIM';

  @override
  String get checkoutEsimConfirmWhat => 'شو يعني؟';

  @override
  String get checkoutEsimSheetTitle => 'تأكد إنه موبايلك بيدعم eSIM';

  @override
  String get checkoutEsimSheetBody =>
      'الشريحة الإلكترونية بتشتغل بس على الأجهزة اللي بتدعم eSIM.';

  @override
  String get checkoutEsimSheetConfirm => 'موبايلي بيدعم، كمّل الدفع';

  @override
  String get checkoutEsimSheetCheck => 'افحص موبايلي';

  @override
  String get checkoutTitle => 'الدفع';

  @override
  String get checkoutChange => 'تغيير';

  @override
  String get checkoutDataOnly => 'إنترنت فقط، بدون رقم أو مكالمات';

  @override
  String get checkoutDeliveryTitle => 'وين نبعتلك الشريحة؟';

  @override
  String get checkoutWhatsappLabel => 'رقم واتساب';

  @override
  String get checkoutWhatsappHelper =>
      'رح نبعتلك الشريحة وخطوات التثبيت على واتساب';

  @override
  String get checkoutPaymentTitle => 'طريقة الدفع';

  @override
  String get checkoutCliqSubtitle => 'تحويل فوري من تطبيق بنكك';

  @override
  String checkoutMethodDiscount(String percent) {
    return 'خصم $percent%';
  }

  @override
  String get checkoutPackagePrice => 'سعر الباقة';

  @override
  String get checkoutPackageDiscount => 'خصم الباقة';

  @override
  String get checkoutCouponDiscount => 'خصم الكود';

  @override
  String get checkoutPaymentDiscount => 'خصم الدفع بـ CliQ';

  @override
  String get checkoutTotal => 'الإجمالي';

  @override
  String get checkoutPayNow => 'ادفع الآن';

  @override
  String get checkoutPaying => 'عم نجهّز طلبك...';

  @override
  String get checkoutCompleteOrder => 'إتمام الطلب';

  @override
  String get checkoutCliqFootnote => 'الدفع بيتم من تطبيق بنكك عبر CliQ';

  @override
  String get cliqUnavailableUnavailable =>
      'الدفع بـ CliQ مش متاح هلأ. جرّب بعد شوي أو تواصل معنا على واتساب.';

  @override
  String get cliqUnavailableJordanOnly =>
      'الدفع بـ CliQ متاح بس للحسابات برقم أردني.';

  @override
  String get cliqUnavailablePackage => 'هالباقة ما بتنفع تندفع بـ CliQ.';

  @override
  String get cliqUnavailableDisabled =>
      'الدفع بـ CliQ موقّف على حسابك. تواصل معنا على واتساب.';

  @override
  String get cliqUnavailableDailyLimit =>
      'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.';

  @override
  String get cliqUnavailableOther => 'الدفع بـ CliQ مش متاح لهالطلب.';

  @override
  String get checkoutNoMethodTitle => 'ما في طريقة دفع متاحة';

  @override
  String get checkoutNoMethodSubtitle =>
      'تواصل معنا على واتساب وبنساعدك تكمّل طلبك.';

  @override
  String checkoutNoMethodMessage(String package) {
    return 'مرحبا، بدي أشتري $package وما قدرت أدفع.';
  }

  @override
  String get checkoutPackageGoneTitle => 'هالباقة ما عادت متاحة';

  @override
  String get checkoutPackageGoneSubtitle => 'اختار باقة ثانية من المتجر.';

  @override
  String get checkoutBadRequestTitle => 'ما قدرنا نفتح هالباقة';

  @override
  String get checkoutBadRequestSubtitle => 'ارجع للباقة واختارها من جديد.';

  @override
  String get checkoutBackToStore => 'ارجع للمتجر';

  @override
  String get checkoutBackToPackage => 'ارجع للباقة';

  @override
  String get promoTitle => 'عندك كود خصم؟';

  @override
  String get promoHint => 'أدخل الكود';

  @override
  String get promoApply => 'تطبيق';

  @override
  String get promoRemove => 'إزالة';

  @override
  String get promoApplied => 'تم تطبيق الكود';

  @override
  String promoAppliedSemantics(String code) {
    return 'كود الخصم $code مطبّق';
  }

  @override
  String get promoReducedByFloor =>
      'الخصم أقل من نسبة الكود لأن السعر وصل لأقل حد.';

  @override
  String get couponInvalid => 'هالكود مش صحيح.';

  @override
  String get couponExpired => 'هالكود انتهت صلاحيته.';

  @override
  String get couponUsedUp => 'هالكود خلص، انستخدم لآخر مرة. بتقدر تكمّل بدونه.';

  @override
  String get couponCustomerLimit =>
      'استخدمت هالكود قبل، وما بتقدر تستخدمه كمان مرة. بتقدر تكمّل بدونه.';

  @override
  String get couponNotForPackage => 'هالكود ما بزبط مع هالباقة.';

  @override
  String get couponNotForPaymentMethod => 'هالكود ما بزبط مع الدفع بـ CliQ.';

  @override
  String get couponPackageOfferBetter =>
      'خصم الباقة بوفّرلك أكثر من الكود، فخلّيناه.';

  @override
  String get couponNoSaving => 'هالكود ما بوفّرلك إشي على هالسعر.';

  @override
  String get couponBelowMinimumPrice =>
      'السعر وصل لأقل حد، فما ضل مجال لخصم الكود.';

  @override
  String get couponUnknown => 'ما قدرنا نستخدم هالكود.';

  @override
  String get cliqAliasLabel => 'اسم المستخدم (CliQ Alias)';

  @override
  String get cliqAmountLabel => 'المبلغ';

  @override
  String get cliqAmountHelper => 'حوّل المبلغ بالزبط';

  @override
  String get cliqStepOpenBank => 'افتح تطبيق بنكك واختار تحويل CliQ';

  @override
  String cliqStepTransfer(String alias) {
    return 'حوّل المبلغ على $alias';
  }

  @override
  String get cliqStepComplete => 'بعد التحويل، ارجع هون واكبس إتمام الطلب';

  @override
  String get cliqDailyNote => 'في حد لعدد طلبات CliQ باليوم.';

  @override
  String get cliqGuideSemantics => 'خطوات الدفع بـ CliQ';

  @override
  String get payErrorTryLater => 'الدفع مش متاح هلأ. جرّب كمان شوي.';

  @override
  String get payErrorBadRequest =>
      'صار خطأ بتفاصيل الطلب. ارجع للباقة واختارها من جديد.';

  @override
  String get payErrorTitle => 'ما قدرنا نعمل الطلب';

  @override
  String get payErrorSupportMessage => 'مرحبا، حاولت أدفع على التطبيق وما زبط.';

  @override
  String get orderPaymentCliq => 'CliQ';

  @override
  String get orderPaymentCard => 'بطاقة';

  @override
  String get orderPaymentAgent => 'عن طريق وكيل';

  @override
  String get orderPaymentOther => 'طريقة دفع ثانية';

  @override
  String get installTitle => 'التثبيت';

  @override
  String get installNowTitle => 'ثبّت الشريحة هلأ';

  @override
  String get installNowSubtitle => 'ثبّتها قبل ما تسافر وإنت متصل بالإنترنت';

  @override
  String get installDelivered => 'انبعتت الشريحة على واتساب';

  @override
  String get installQuick => 'تثبيت سريع';

  @override
  String get installQuickHint =>
      'بعض الأجهزة ما بتدعم التثبيت السريع، استخدم رمز QR تحت';

  @override
  String get installQuickHintCompact =>
      'بعض الأجهزة ما بتدعم التثبيت السريع، استخدم رمز QR';

  @override
  String get installShowQr => 'عرض رمز QR';

  @override
  String get installOrScan => 'أو امسح الرمز';

  @override
  String get installScanHint => 'امسح الرمز من جهاز ثاني';

  @override
  String get installSaveImage => 'حفظ الصورة';

  @override
  String get installSteps => 'خطوات التثبيت';

  @override
  String get installStepsSubtitle => 'ثبّتها بنفسك خلال دقائق';

  @override
  String get installInstalled => 'الشريحة مثبّتة على جهازك';

  @override
  String get installReinstallNote =>
      'إذا حذفت الشريحة، بتقدر ترجع تثبّتها بنفس الرمز على نفس الجهاز بس';

  @override
  String get installPreparingTitle => 'عم نجهّز شريحتك';

  @override
  String get installPreparingSubtitle =>
      'بيانات التثبيت رح تظهر هون لحالها أول ما تجهز.';

  @override
  String get installLateTitle => 'بيانات التثبيت تأخّرت';

  @override
  String get installLateSubtitle =>
      'مش لازم تتأخر هيك. احكينا على واتساب وبنبعتلك إياها.';

  @override
  String installLateSupportMessage(String orderNumber) {
    return 'مرحبا، طلبي رقم $orderNumber شغّال بس بيانات التثبيت (رمز QR) مش ظاهرة.';
  }

  @override
  String get installOpenFailed =>
      'ما قدرنا نفتح التثبيت السريع. استخدم رمز QR.';

  @override
  String get installSaveFailed => 'ما قدرنا نجهّز الصورة. جرّب مرة ثانية.';

  @override
  String get installShareLink => 'شارك رابط التثبيت';

  @override
  String get installShareFailed => 'ما قدرنا نفتح المشاركة. جرّب مرة ثانية.';

  @override
  String installShareMessage(String url) {
    return 'رابط تثبيت شريحة جوروم: $url';
  }

  @override
  String get installQrSemantics => 'رمز QR لتثبيت الشريحة';

  @override
  String get orderPendingTitle => 'استلمنا طلبك';

  @override
  String get orderPendingSubtitle => 'رح نأكد طلبك أول ما يوصلنا التحويل.';

  @override
  String get orderAwaitingConfirmation => 'بانتظار التأكيد';

  @override
  String get orderTrack => 'متابعة الطلب';

  @override
  String get orderNoEsim => 'حوّلت وما وصلتني الشريحة؟';

  @override
  String orderNoEsimMessage(String orderNumber) {
    return 'مرحبا، حوّلت لطلب رقم $orderNumber وما وصلتني الشريحة.';
  }

  @override
  String get orderBackToStore => 'رجوع للمتجر';

  @override
  String get orderLoadFailed => 'ما قدرنا نجيب تفاصيل الطلب.';

  @override
  String orderWhatsAppChipSemantics(String phone) {
    return 'رح نبعتلك الشريحة على واتساب $phone';
  }

  @override
  String orderNumberSemantics(String orderNumber) {
    return 'رقم الطلب $orderNumber';
  }

  @override
  String get orderMethodRowLabel => 'طريقة الدفع';

  @override
  String get orderNumberLabel => 'رقم الطلب';

  @override
  String get orderSuccessTitle => 'تم الشراء بنجاح';

  @override
  String get orderSuccessSubtitle =>
      'بعتنالك الشريحة وخطوات التثبيت على واتساب';

  @override
  String get orderSuccessPreparingSubtitle =>
      'عم نجهّز شريحتك، ورح نبعتلك ياها على واتساب كمان';

  @override
  String get orderFailedGenericTitle => 'ما قدرنا نكمّل طلبك';

  @override
  String get orderCancelledTitle => 'انلغى طلبك';

  @override
  String get orderFailedTitle => 'ما قدرنا نجهّز شريحتك';

  @override
  String get orderRejectedReason =>
      'ما وصلنا التحويل، فلغينا الطلب. إذا حوّلت المبلغ، احكي معنا على واتساب.';

  @override
  String get orderCancelledReason =>
      'انلغى الطلب. إذا عندك أي سؤال، احكي معنا على واتساب.';

  @override
  String get orderFailedReason =>
      'صار خطأ وإحنا نجهّز شريحتك. إذا دفعت، احكي معنا على واتساب ورح نحلها.';

  @override
  String get orderFailedGenericReason =>
      'إذا عندك أي سؤال عن الطلب، احكي معنا على واتساب.';

  @override
  String get orderSupportTitle => 'عندك مشكلة بهالطلب؟';

  @override
  String get orderSupportSubtitle => 'رح نبعت رقم الطلب مع رسالتك';

  @override
  String orderSupportMessage(String orderNumber) {
    return 'مرحبا، عندي سؤال عن طلب رقم $orderNumber.';
  }

  @override
  String get orderActionEsimDetails => 'تفاصيل الشريحة';

  @override
  String get orderActionCompletePayment => 'كمّل الدفع';

  @override
  String get orderPriceUnknown => '—';

  @override
  String usageUsedOf(String used, String total) {
    return 'مستخدم $used من $total';
  }

  @override
  String usageUsed(String used) {
    return 'مستخدم $used بالمجمل';
  }

  @override
  String usageLeft(String remaining) {
    return 'متبقي $remaining';
  }

  @override
  String get usageUnavailable => 'بيانات الاستهلاك مش متوفرة لسا';

  @override
  String usageLastUpdated(String time) {
    return 'آخر تحديث: $time';
  }

  @override
  String get relativeJustNow => 'هلأ';

  @override
  String relativeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count دقيقة',
      few: 'قبل $count دقائق',
      two: 'قبل دقيقتين',
      one: 'قبل دقيقة',
    );
    return '$_temp0';
  }

  @override
  String relativeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count ساعة',
      few: 'قبل $count ساعات',
      two: 'قبل ساعتين',
      one: 'قبل ساعة',
    );
    return '$_temp0';
  }

  @override
  String get esimsTitle => 'طلباتي';

  @override
  String get esimsEmptyTitle => 'ما عندك طلبات لسا';

  @override
  String get esimsEmptySubtitle => 'أول ما تشتري شريحة، بيطلع طلبك هون';

  @override
  String get esimsBrowsePlans => 'تصفّح الباقات';

  @override
  String get esimsLoadMoreFailed => 'ما قدرنا نجيب باقي الطلبات';

  @override
  String get esimsRefreshFailed => 'ما قدرنا نحدّث الطلبات، جرّب كمان شوي';

  @override
  String get orderDetailsTitle => 'تفاصيل الطلب';

  @override
  String get orderProcessingMessage =>
      'وصلنا الدفع وعم نجهّز شريحتك، ورح نبعتلك ياها على واتساب أول ما تجهز';

  @override
  String get orderAwaitingPaymentMessage =>
      'حوّل المبلغ عن طريق CliQ ورح نأكد طلبك أول ما يوصلنا التحويل';

  @override
  String get orderHidePaymentDetails => 'إخفاء تفاصيل الدفع';

  @override
  String get orderCliqDetailsTitle => 'تفاصيل التحويل';

  @override
  String orderCouponChipSemantics(String code) {
    return 'كود الخصم $code';
  }

  @override
  String get installStepsWatchVideo => 'شوف الفيديو';

  @override
  String get installStepsEmptyTitle => 'ما في خطوات تثبيت هلّأ';

  @override
  String get installStepsEmptySubtitle =>
      'فريقنا بساعدك تثبّت شريحتك خطوة بخطوة على واتساب';

  @override
  String get installStepsSupportMessage => 'مرحبا، بدي مساعدة بتثبيت الشريحة';

  @override
  String get installStepsBrandTitle => 'شو نوع جهازك؟';

  @override
  String get installStepsBrandNotListed => 'جهازي مش موجود';

  @override
  String get installStepsImage => 'صورة من الخطوات';

  @override
  String get installStepsImageZoomHint => 'اضغط عشان تكبّر الصورة';

  @override
  String get installStepsImageError => 'ما قدرنا نحمّل الصورة';

  @override
  String get installStepsImageRetry => 'اضغط وجرّب كمان مرة';

  @override
  String get installStepsImageClose => 'سكّر';

  @override
  String orderExpiredOn(String date) {
    return 'انتهت الباقة بتاريخ $date';
  }

  @override
  String get orderTopUp => 'اشحن الشريحة';

  @override
  String orderTopUpMessage(
    String destination,
    String plan,
    String orderNumber,
  ) {
    return 'مرحبا، بدي أشحن شريحة $destination، باقة $plan، رقم الطلب $orderNumber.';
  }

  @override
  String get orderBuyNewPlan => 'اشتري باقة جديدة';

  @override
  String get profileTitle => 'حسابي';

  @override
  String get profileEditAccount => 'تعديل الحساب';

  @override
  String get profileAddEmail => 'أضف إيميل';

  @override
  String get profileMenuOrders => 'طلباتي';

  @override
  String get profileMenuLanguage => 'اللغة';

  @override
  String get profileMenuChangePassword => 'تغيير كلمة السر';

  @override
  String get profileMenuNotifications => 'الإشعارات';

  @override
  String get profileMenuHelp => 'المساعدة';

  @override
  String get profileMenuPaymentMethods => 'طرق الدفع المحفوظة';

  @override
  String get languageNameArabic => 'العربية';

  @override
  String get languageNameEnglish => 'English';

  @override
  String get profileLogout => 'تسجيل الخروج';

  @override
  String get profileLogoutConfirmTitle => 'بدك تسجّل خروج؟';

  @override
  String get profileLogoutConfirmMessage =>
      'رح تحتاج تسجّل دخولك مرة ثانية عشان تشوف طلباتك.';

  @override
  String get profileDeleteAccount => 'حذف الحساب';

  @override
  String get pushAskTitle => 'بدك نخبرك لما تجهز شريحتك؟';

  @override
  String get pushAskBody =>
      'منبعتلك إشعار لما تجهز شريحتك، وإذا صار أي إشي على طلبك.';

  @override
  String get pushAskYes => 'آه، خبّروني';

  @override
  String get pushAskNotNow => 'مش هلّق';

  @override
  String get pushStateOn => 'شغّالة';

  @override
  String get pushStateOff => 'مطفية';

  @override
  String get pushBannerMessage =>
      'فعّل الإشعارات عشان نخبرك أول ما تجهز شريحتك';

  @override
  String get pushBannerAction => 'فعّلها';

  @override
  String get pushBannerDismiss => 'سكّر';

  @override
  String get pushChannelOrders => 'الطلبات';

  @override
  String get pushChannelOrdersDescription =>
      'لما تجهز شريحتك أو يتغيّر وضع طلبك';

  @override
  String get pushChannelUsage => 'الاستهلاك';

  @override
  String get pushChannelUsageDescription => 'لما تقرّب باقتك تخلص';

  @override
  String profileVersion(String version) {
    return 'جوروم • الإصدار $version';
  }

  @override
  String get deleteAccountConfirmTitle => 'بدك تحذف حسابك؟';

  @override
  String get deleteAccountConfirmMessage =>
      'رح ينحذف حسابك وما بتقدر ترجّعه. طلباتك القديمة بتضل محفوظة عنا.';

  @override
  String get deleteAccountContinue => 'متابعة';

  @override
  String get deleteAccountPasswordTitle => 'اكتب كلمة السر';

  @override
  String get deleteAccountPasswordMessage =>
      'عشان نتأكد إنه إنت، اكتب كلمة السر الحالية.';

  @override
  String get deleteAccountPasswordLabel => 'كلمة السر الحالية';

  @override
  String get deleteAccountWrongPassword => 'كلمة السر غلط';

  @override
  String deleteAccountLocked(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة',
      few: '$minutes دقايق',
      two: 'دقيقتين',
      one: 'دقيقة',
    );
    return 'حاولت كثير. جرّب كمان $_temp0';
  }

  @override
  String get deleteAccountOpenOrders =>
      'ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب.';

  @override
  String get deleteAccountFailed =>
      'ما قدرنا نحذف حسابك هلأ، جرّب مرة ثانية بعد شوي';

  @override
  String get deleteAccountSubmit => 'احذف حسابي';

  @override
  String get deleteAccountDeleting => 'جاري الحذف...';

  @override
  String get deleteAccountDone => 'انحذف حسابك';

  @override
  String get editAccountTitle => 'تعديل الحساب';

  @override
  String get editAccountNameInvalid => 'الاسم لازم يكون بين 2 و100 حرف';

  @override
  String get editAccountPhoneHelper =>
      'على هالرقم بتوصلك الشريحة عبر واتساب. ما بتقدر تغيّره.';

  @override
  String get editAccountPhoneSupportLead => 'لأي مساعدة تواصل معنا على';

  @override
  String get editAccountPhoneSupportLink => 'واتساب';

  @override
  String get editAccountPhoneSupportMessage =>
      'مرحبا، بدي أغيّر رقم الموبايل بحسابي';

  @override
  String get editAccountSave => 'حفظ التغييرات';

  @override
  String get editAccountSaving => 'جاري الحفظ...';

  @override
  String get editAccountSaved => 'تم حفظ التغييرات';

  @override
  String get editAccountFailed =>
      'ما قدرنا نحفظ التغييرات، جرّب مرة ثانية بعد شوي';

  @override
  String get confirmPasswordTitle => 'أكّد كلمة السر';

  @override
  String get confirmPasswordMessage =>
      'عشان تغيّر الإيميل، اكتب كلمة السر الحالية.';

  @override
  String get confirmPasswordAddEmailMessage =>
      'عشان تضيف الإيميل، اكتب كلمة السر الحالية.';

  @override
  String get confirmPasswordRemoveEmailMessage =>
      'رح نشيل الإيميل من حسابك. عشان تأكّد، اكتب كلمة السر الحالية.';

  @override
  String get confirmPasswordAction => 'تأكيد';

  @override
  String get changePasswordCurrentLabel => 'كلمة السر الحالية';

  @override
  String get changePasswordWrongCurrent => 'كلمة السر الحالية غلط';

  @override
  String get changePasswordUnchanged =>
      'كلمة السر الجديدة لازم تكون غير الحالية';

  @override
  String get changePasswordFailed =>
      'ما قدرنا نغيّر كلمة السر، جرّب مرة ثانية بعد شوي';

  @override
  String get changePasswordDoneTitle => 'تم التحديث بنجاح!';

  @override
  String get changePasswordDoneMessage =>
      'من هلأ سجّل دخولك بكلمة السر الجديدة. ضلّيت مسجّل على هالجهاز، وطلّعناك من باقي الأجهزة.';

  @override
  String get changePasswordBackToAccount => 'رجوع للحساب';

  @override
  String get helpSearchHint => 'ابحث عن سؤالك...';

  @override
  String get helpGuidesTitle => 'أدلة التثبيت';

  @override
  String get helpGuideIphone => 'تثبيت على iPhone';

  @override
  String get helpGuideAndroid => 'تثبيت على Android';

  @override
  String get helpGuideSubtitle => 'خطوة بخطوة';

  @override
  String get helpFaqTitle => 'أسئلة شائعة';

  @override
  String get helpFaqEmptyTitle => 'ما لقينا سؤال زي هيك';

  @override
  String get helpFaqEmptySubtitle => 'جرّب كلمة ثانية، أو احكينا على واتساب.';

  @override
  String get faqGroupBeforeBuying => 'قبل الشراء';

  @override
  String get faqGroupInstall => 'التثبيت والتفعيل';

  @override
  String get faqGroupUsage => 'الاستخدام';

  @override
  String get faqGroupPayment => 'الدفع والاسترجاع';

  @override
  String get faqWhatIsEsimQ => 'شو هي شريحة eSIM؟';

  @override
  String get faqWhatIsEsimA =>
      'شريحة رقمية بتنزل على جهازك من غير شريحة بلاستيك. بتشتري الباقة من التطبيق، وبتوصلك الشريحة على واتساب عشان تثبّتها.';

  @override
  String get faqDeviceSupportQ => 'كيف بعرف إذا جهازي بيدعم eSIM؟';

  @override
  String get faqDeviceSupportA =>
      'اطلب ‎*#06#‎ من شاشة الاتصال: إذا طلعلك رقم EID فجهازك بيدعمها. إذا مش متأكد احكينا على واتساب.';

  @override
  String get faqCallsQ => 'هل الشريحة فيها رقم ومكالمات؟';

  @override
  String get faqCallsA =>
      'باقاتنا باقات إنترنت. رقمك الأساسي بضل على شريحتك العادية، وبتقدر تحكي وتبعث رسائل عبر تطبيقات زي واتساب.';

  @override
  String get faqWhenInstallQ => 'متى لازم أثبّت الشريحة؟';

  @override
  String get faqWhenInstallA =>
      'ثبّتها قبل ما تسافر وانت على Wi-Fi ثابت. أيام الباقة بتبلّش يا من التثبيت يا من أول استخدام، حسب الباقة.';

  @override
  String get faqNoInternetQ => 'ثبّتت الشريحة بس ما في إنترنت';

  @override
  String get faqNoInternetA =>
      'تأكد إنك مختار شريحة Jawroam لبيانات الجوال، وإنك مشغّل تجوال البيانات (Data Roaming) عليها. إذا ضلّت المشكلة احكينا على واتساب.';

  @override
  String get faqRoamingQ => 'كيف بشغّل تجوال البيانات؟';

  @override
  String get faqRoamingA =>
      'من الإعدادات افتح بيانات الجوال (أو الشبكة)، اختار شريحة Jawroam، وشغّل تجوال البيانات.';

  @override
  String get faqUsageQ => 'كيف بعرف قديش ضايلي إنترنت؟';

  @override
  String get faqUsageA =>
      'من تبويب «شرائحي» افتح الشريحة، وبتشوف قديش استهلكت وقديش ضايلك.';

  @override
  String get faqRanOutQ => 'خلصت باقتي، شو بعمل؟';

  @override
  String get faqRanOutA =>
      'إذا شريحتك بتنشحن، اكبس «اشحن الشريحة» بصفحتها ومنشحنلك ياها على واتساب. غير هيك بتقدر تشتري باقة جديدة لنفس الوجهة من المتجر.';

  @override
  String get faqMultiCountryQ => 'هل بقدر أستعمل الشريحة بأكثر من دولة؟';

  @override
  String get faqMultiCountryA =>
      'باقة الدولة بتشتغل بهديك الدولة بس. باقات المناطق والباقات العالمية بتشتغل بكل الدول المشمولة فيها.';

  @override
  String get faqPaymentMethodsQ => 'شو طرق الدفع المتاحة؟';

  @override
  String get faqPaymentMethodsA =>
      'طرق الدفع المتاحة بتطلعلك بصفحة الدفع، ومنها تحويل CliQ من تطبيق بنكك.';

  @override
  String get faqCliqQ => 'كيف بدفع بـ CliQ؟';

  @override
  String get faqCliqA =>
      'اختار CliQ بصفحة الدفع، وبيطلعلك الاسم المستعار (Alias) والمبلغ. حوّل من تطبيق بنكك، وأول ما يوصلنا التحويل بنأكد طلبك وبتوصلك الشريحة على واتساب. في حد لعدد طلبات CliQ باليوم.';

  @override
  String get faqRefundQ => 'هل بقدر أسترجع المبلغ؟';

  @override
  String get faqRefundA =>
      'شروط الاسترجاع موجودة بالشروط والأحكام. إذا عندك مشكلة بطلبك احكينا على واتساب وبنساعدك.';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get notificationsMarkAllRead => 'تحديد الكل كمقروء';

  @override
  String get notificationsTabAll => 'الكل';

  @override
  String get notificationsTabUnread => 'غير مقروءة';

  @override
  String notificationsTabUnreadCount(String count) {
    return 'غير مقروءة ($count)';
  }

  @override
  String get notificationsGroupToday => 'اليوم';

  @override
  String get notificationsGroupYesterday => 'أمس';

  @override
  String get notificationsGroupEarlier => 'سابقاً';

  @override
  String get relativeYesterday => 'أمس';

  @override
  String relativeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count يوم',
      few: 'قبل $count أيام',
      two: 'قبل يومين',
      one: 'قبل يوم',
    );
    return '$_temp0';
  }

  @override
  String get notificationsEmptyTitle => 'ما عندك إشعارات لسا';

  @override
  String get notificationsEmptySubtitle =>
      'رح نخبرك هون أول ما تجهز شريحتك أو يصير إشي على طلبك.';

  @override
  String get notificationsUnreadEmptyTitle => 'ما في إشعارات جديدة';

  @override
  String get notificationsUnreadEmptySubtitle => 'قرأت كل إشعاراتك.';

  @override
  String get notificationsRefreshFailed =>
      'ما قدرنا نحدّث الإشعارات، جرّب كمان شوي';

  @override
  String get notificationsLoadMoreFailed => 'ما قدرنا نجيب باقي الإشعارات';

  @override
  String get notificationsMarkAllFailed =>
      'ما قدرنا نحدّد الكل كمقروء، جرّب مرة ثانية';

  @override
  String notificationsBellLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'الإشعارات، $count إشعار مش مقروء',
      few: 'الإشعارات، $count إشعارات مش مقروءة',
      two: 'الإشعارات، إشعارين مش مقروءين',
      one: 'الإشعارات، إشعار واحد مش مقروء',
      zero: 'الإشعارات',
    );
    return '$_temp0';
  }

  @override
  String get notificationUnreadLabel => 'مش مقروء';

  @override
  String get checkoutOpenOrderTitle => 'عندك طلب CliQ مفتوح اليوم';

  @override
  String get checkoutOpenOrderAwaiting =>
      'لسا ما حوّلت؟ افتح طلبك وبتلاقي تفاصيل التحويل.';

  @override
  String get checkoutOpenOrderProcessing =>
      'وصلنا تحويلك وعم نجهّز شريحتك. افتح طلبك وتابعه.';

  @override
  String get checkoutOpenOrderAction => 'افتح الطلب';

  @override
  String get orderCliqMissingTitle => 'ما قدرنا نعرض تفاصيل التحويل';

  @override
  String get orderCliqMissingMessage =>
      'طلبك محفوظ، بس تفاصيل الدفع بـ CliQ ما وصلتنا. لا تحوّل هلأ، راسلنا على واتساب ومنبعتلك ياها.';

  @override
  String orderCliqMissingSupportMessage(String orderNumber) {
    return 'مرحبا، طلبي رقم $orderNumber مش ظاهرة فيه تفاصيل التحويل بـ CliQ.';
  }

  @override
  String get profileLoggingOut => 'عم نسجّل خروجك…';

  @override
  String get notFoundTitle => 'ما لقينا هالصفحة';

  @override
  String get notFoundMessage => 'الرابط غلط أو قديم. رح نرجّعك للمتجر.';

  @override
  String get refreshFailed => 'ما قدرنا نحدّث الصفحة، جرّب كمان شوي';
}
