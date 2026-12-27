import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'جوروم'**
  String get appTitle;

  /// Symbol shown after JOD amounts, e.g. 9.50 د.أ.
  ///
  /// In ar, this message translates to:
  /// **'د.أ'**
  String get currencyJod;

  /// Days left before an active eSIM expires (11.1.1c). 0 means it has expired.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{انتهت مدة الباقة} =1{متبقي يوم واحد على انتهاء الباقة} =2{متبقي يومين على انتهاء الباقة} few{متبقي {count} أيام على انتهاء الباقة} other{متبقي {count} يوم على انتهاء الباقة}}'**
  String daysLeft(int count);

  /// Data amount of an unlimited plan, in place of "5 GB".
  ///
  /// In ar, this message translates to:
  /// **'غير محدودة'**
  String get dataUnlimited;

  /// Package title built by the app (TASKS.md "Package titles"), e.g. تركيا • 5 GB • 7 أيام.
  ///
  /// In ar, this message translates to:
  /// **'{destination} • {data} • {days}'**
  String packageTitle(String destination, String data, String days);

  /// Data amount in GB, e.g. 5 GB. The amount uses Western digits.
  ///
  /// In ar, this message translates to:
  /// **'{amount} GB'**
  String dataGb(String amount);

  /// Data amount in MB, for packages under 1 GB, e.g. 500 MB.
  ///
  /// In ar, this message translates to:
  /// **'{amount} MB'**
  String dataMb(String amount);

  /// A package's duration, e.g. 7 أيام, 15 يوم (as in Stitch 11.1).
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{يوم واحد} =2{يومين} few{{count} أيام} other{{count} يوم}}'**
  String packageDays(int count);

  /// Bottom tab 1: the Store (01).
  ///
  /// In ar, this message translates to:
  /// **'المتجر'**
  String get tabStore;

  /// Bottom tab 2: My eSIMs (11.1).
  ///
  /// In ar, this message translates to:
  /// **'شرائحي'**
  String get tabEsims;

  /// Bottom tab 3: Account / Profile (11).
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get tabAccount;

  /// Shown on Login (10) after the server ended the session (401 unauthenticated).
  ///
  /// In ar, this message translates to:
  /// **'انتهت جلستك. سجّل دخولك مرة ثانية.'**
  String get sessionExpiredMessage;

  /// Default text next to the spinner on a button while its action runs.
  ///
  /// In ar, this message translates to:
  /// **'جاري الإرسال...'**
  String get buttonLoading;

  /// Label above the total price in the sticky bottom bar, e.g. on checkout.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي'**
  String get ctaTotal;

  /// Tooltip of the eye button that shows a hidden password.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة السر'**
  String get passwordShow;

  /// Tooltip of the eye button that hides a shown password.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء كلمة السر'**
  String get passwordHide;

  /// Tooltip of the X button that clears a search field.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get searchClear;

  /// Cancel button of a confirm dialog.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get actionCancel;

  /// Retry button of an error view (Stitch 10.4b).
  ///
  /// In ar, this message translates to:
  /// **'جرّب مرة ثانية'**
  String get actionRetry;

  /// Log in button, for example in the in-tab guest prompt.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get actionLogin;

  /// Screen-reader label of loading skeletons.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحميل'**
  String get loadingLabel;

  /// Error view title when there was no response (offline, timeout).
  ///
  /// In ar, this message translates to:
  /// **'ما في اتصال بالإنترنت'**
  String get errorOfflineTitle;

  /// Error view message when offline (Stitch 10.4b).
  ///
  /// In ar, this message translates to:
  /// **'تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'**
  String get errorOfflineMessage;

  /// Error view title for any other error.
  ///
  /// In ar, this message translates to:
  /// **'صار خطأ'**
  String get errorGenericTitle;

  /// Error view message when the server sent no message.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نكمّل طلبك، جرّب مرة ثانية بعد شوي'**
  String get errorGenericMessage;

  /// Title of the in-tab login prompt on My eSIMs and Account for guests.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخولك'**
  String get guestPromptTitle;

  /// Subtitle of the in-tab login prompt for guests.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخولك عشان تشوف شرائحك وطلباتك وتدير حسابك'**
  String get guestPromptSubtitle;

  /// Order status chip: awaiting_payment (Stitch 11.1).
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الدفع'**
  String get orderStatusAwaitingPayment;

  /// Order status chip: processing (paid, eSIM being prepared).
  ///
  /// In ar, this message translates to:
  /// **'قيد التجهيز'**
  String get orderStatusProcessing;

  /// Order status chip: ready (eSIM ready to install).
  ///
  /// In ar, this message translates to:
  /// **'جاهزة للتثبيت'**
  String get orderStatusReady;

  /// Order status chip: active (Stitch 11.1.1).
  ///
  /// In ar, this message translates to:
  /// **'نشطة'**
  String get orderStatusActive;

  /// Order status chip: expired.
  ///
  /// In ar, this message translates to:
  /// **'منتهية'**
  String get orderStatusExpired;

  /// Order status chip: cancelled (Stitch 11.1).
  ///
  /// In ar, this message translates to:
  /// **'ملغاة'**
  String get orderStatusCancelled;

  /// Order status chip: failed.
  ///
  /// In ar, this message translates to:
  /// **'فشلت'**
  String get orderStatusFailed;

  /// Screen-reader label and tooltip of the floating WhatsApp button.
  ///
  /// In ar, this message translates to:
  /// **'تواصل معنا على واتساب'**
  String get whatsappFabLabel;

  /// WhatsApp support card title (Stitch 11.6).
  ///
  /// In ar, this message translates to:
  /// **'تواصل معنا على واتساب'**
  String get whatsappCardTitle;

  /// WhatsApp support card subtitle (Stitch 11.6).
  ///
  /// In ar, this message translates to:
  /// **'فريقنا جاهز يساعدك 24/7'**
  String get whatsappCardSubtitle;

  /// WhatsApp support card button (Stitch 11.6).
  ///
  /// In ar, this message translates to:
  /// **'ابدأ المحادثة'**
  String get whatsappCardAction;

  /// Button of the compact WhatsApp support row (Stitch 11.1.1).
  ///
  /// In ar, this message translates to:
  /// **'تواصل معنا'**
  String get whatsappContactUs;

  /// Toast when WhatsApp could not be opened.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح واتساب'**
  String get whatsappOpenFailed;

  /// Tagline under the logo on Splash (00).
  ///
  /// In ar, this message translates to:
  /// **'إنترنت معك وين ما تسافر'**
  String get splashTagline;

  /// Title of the update-required screen.
  ///
  /// In ar, this message translates to:
  /// **'لازم تحدّث التطبيق'**
  String get updateRequiredTitle;

  /// Subtitle of the update-required screen.
  ///
  /// In ar, this message translates to:
  /// **'هالنسخة ما عادت شغّالة. حدّث جوروم من المتجر عشان تكمّل.'**
  String get updateRequiredSubtitle;

  /// Button that opens the app's store page.
  ///
  /// In ar, this message translates to:
  /// **'حدّث التطبيق'**
  String get updateRequiredAction;

  /// Toast when the store page could not be opened.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح المتجر. حدّث التطبيق من المتجر مباشرة.'**
  String get updateRequiredStoreFailed;

  /// Before a starting price on destination rows: "من 3.00 د.أ".
  ///
  /// In ar, this message translates to:
  /// **'من'**
  String get priceFrom;

  /// How many countries a region or global plan covers (Stitch 01: "35 دولة", "6 دول").
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{دولة واحدة} =2{دولتين} few{{count} دول} other{{count} دولة}}'**
  String destinationCountriesCount(int count);

  /// Badge on a popular destination row.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر طلباً'**
  String get destinationPopularBadge;

  /// Screen-reader label of a destination row.
  ///
  /// In ar, this message translates to:
  /// **'{name}، من {price}'**
  String destinationRowLabel(String name, String price);

  /// Screen-reader label for the "+29" after a stack of flags.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{ودولة أخرى} =2{ودولتين أخريين} few{و{count} دول أخرى} other{و{count} دولة أخرى}}'**
  String flagStackMoreLabel(int count);

  /// Toast when a web link (for example from a promo banner) could not be opened.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح الرابط'**
  String get linkOpenFailed;

  /// Screen-reader label of a promo banner: its title and position, e.g. "تركيا بأسعار مميزة، 1 من 5".
  ///
  /// In ar, this message translates to:
  /// **'{title}، {index} من {count}'**
  String promoCarouselSlideLabel(String title, int index, int count);

  /// Compat banner (01, 02): this phone supports eSIM, model unknown.
  ///
  /// In ar, this message translates to:
  /// **'جهازك بيدعم eSIM'**
  String get compatSupported;

  /// Compat banner: this phone, named, supports eSIM.
  ///
  /// In ar, this message translates to:
  /// **'جهازك {device} بيدعم eSIM'**
  String compatSupportedDevice(String device);

  /// Compat banner (02a, 03b): support not known yet. The MVP always shows this one.
  ///
  /// In ar, this message translates to:
  /// **'هل جهازك بيدعم eSIM؟'**
  String get compatUnknown;

  /// Compat banner (02b, 03a): this phone doesn't support eSIM, model unknown.
  ///
  /// In ar, this message translates to:
  /// **'جهازك ما بيدعم eSIM'**
  String get compatUnsupported;

  /// Compat banner: this phone, named, doesn't support eSIM.
  ///
  /// In ar, this message translates to:
  /// **'جهازك {device} ما بيدعم eSIM'**
  String compatUnsupportedDevice(String device);

  /// Compat banner link that opens the device check (unknown state).
  ///
  /// In ar, this message translates to:
  /// **'افحص'**
  String get compatCheck;

  /// Compat banner link that opens the device check (supported and unsupported states).
  ///
  /// In ar, this message translates to:
  /// **'فحص جهاز آخر'**
  String get compatCheckAnother;

  /// Store (01) search box placeholder; tapping it opens All destinations (01.1).
  ///
  /// In ar, this message translates to:
  /// **'وين بدك شريحة eSIM؟'**
  String get storeSearchHint;

  /// Store and All destinations tab: countries.
  ///
  /// In ar, this message translates to:
  /// **'دول'**
  String get storeTabCountries;

  /// Store and All destinations tab: regions.
  ///
  /// In ar, this message translates to:
  /// **'مناطق'**
  String get storeTabRegions;

  /// Store and All destinations tab: global plans.
  ///
  /// In ar, this message translates to:
  /// **'عالمية'**
  String get storeTabGlobal;

  /// Store (01) heading over the popular countries list.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر طلباً'**
  String get storeMostPopular;

  /// Store (01) heading over the featured regions and global destinations (home.featured_regions), below the popular countries.
  ///
  /// In ar, this message translates to:
  /// **'وجهات مميزة'**
  String get storeFeaturedRegions;

  /// Store (01) link under the popular countries to All destinations (01.1). count is "+190" (the number of countries with packages), already in Western digits and an LTR isolate.
  ///
  /// In ar, this message translates to:
  /// **'عرض كل الدول ({count})'**
  String storeShowAllCountries(String count);

  /// Store (01) when a tab has no destinations.
  ///
  /// In ar, this message translates to:
  /// **'ما في وجهات هون حالياً'**
  String get storeListEmpty;

  /// Store (01) when the Regions or Global list fails to load, above the try-again button.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحمّل الوجهات'**
  String get storeDestinationsFailed;

  /// All destinations (01.1) title.
  ///
  /// In ar, this message translates to:
  /// **'كل الوجهات'**
  String get allDestinationsTitle;

  /// All destinations (01.1) search box placeholder.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن وجهة...'**
  String get allDestinationsSearchHint;

  /// All destinations (01.1) count line on the Regions tab (results of the current search).
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{منطقة واحدة} =2{منطقتين} few{{count} مناطق} other{{count} منطقة}}'**
  String allDestinationsRegionsCount(int count);

  /// All destinations (01.1) count line on the Global tab (results of the current search).
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{باقة عالمية واحدة} =2{باقتين عالميتين} few{{count} باقات عالمية} other{{count} باقة عالمية}}'**
  String allDestinationsGlobalCount(int count);

  /// All destinations (01.1) title when a search finds nothing on this tab.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا نتيجة'**
  String get allDestinationsNoResults;

  /// All destinations (01.1) under the no-results title, above links to the other tabs.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تبحث بتاب ثاني'**
  String get allDestinationsNoResultsHint;

  /// Hero strip of a region or global page (03): how many countries one eSIM covers (Stitch 03: "34 دولة بشريحة وحدة"). countries is destinationCountriesCount, for example "34 دولة".
  ///
  /// In ar, this message translates to:
  /// **'{countries} بشريحة وحدة'**
  String heroStripCountries(String countries);

  /// Screen-reader label of the operators line on the hero strip of a country page (02). operators is the operator names joined with " • ".
  ///
  /// In ar, this message translates to:
  /// **'الشبكات: {operators}'**
  String heroStripOperatorsLabel(String operators);

  /// Glass chip with a green dot on the hero strip of 02 and 03, shown only when every package of the destination has validity_starts = on_first_use (API.md §2.3): the days start counting on first use.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ عند أول استخدام'**
  String get heroChipStartsOnFirstUse;

  /// Package card (02, 03): the data line of an unlimited package (Stitch: "غير محدودة ∞").
  ///
  /// In ar, this message translates to:
  /// **'غير محدودة ∞'**
  String get packageCardUnlimited;

  /// Package card (02, 03): how long the package lasts (Stitch: "صالحة 7 أيام"). days is packageDays.
  ///
  /// In ar, this message translates to:
  /// **'صالحة {days}'**
  String packageCardValidity(String days);

  /// Package card, unlimited: the high-speed allowance when daily_cap.period isn't "day" (the period is unknown, API.md §2.3). data is "1 GB" in an LTR isolate.
  ///
  /// In ar, this message translates to:
  /// **'{data} بسرعة عالية'**
  String packageCardCap(String data);

  /// Package card, unlimited: the high-speed allowance when daily_cap.period = "day". data is "1 GB" in an LTR isolate.
  ///
  /// In ar, this message translates to:
  /// **'{data} بسرعة عالية يومياً'**
  String packageCardCapDaily(String data);

  /// Package card, unlimited: the cap followed by the speed after it (daily_cap.after_cap, in an LTR isolate), for example "1 GB بسرعة عالية يومياً، بعدها 512 Kbps".
  ///
  /// In ar, this message translates to:
  /// **'{cap}، بعدها {speed}'**
  String packageCardCapThen(String cap, String speed);

  /// Gold badge on a package card whose package has badge = best_value (Stitch 02, 03).
  ///
  /// In ar, this message translates to:
  /// **'أفضل قيمة'**
  String get bestValueBadge;

  /// Duration chips (02, 03): the first chip, showing every package of the tab.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get durationChipAll;

  /// How many packages a duration chip covers, for screen readers (the chip shows "(2)").
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{باقة واحدة} =2{باقتين} few{{count} باقات} other{{count} باقة}}'**
  String packageOffersCount(int count);

  /// Screen-reader label of a duration chip: the duration ("7 أيام" or "الكل") and packageOffersCount.
  ///
  /// In ar, this message translates to:
  /// **'{duration}، {plans}'**
  String durationChipLabel(String duration, String plans);

  /// Country page (02): the tab with fixed-data packages.
  ///
  /// In ar, this message translates to:
  /// **'باقات البيانات'**
  String get packagesTabData;

  /// Country page (02): the tab with unlimited packages.
  ///
  /// In ar, this message translates to:
  /// **'غير محدودة'**
  String get packagesTabUnlimited;

  /// Sticky button on 02 / 03 that goes to checkout with the selected package; price is "6.50 د.أ".
  ///
  /// In ar, this message translates to:
  /// **'متابعة • {price}'**
  String packagesContinue(String price);

  /// Country page (02) when the destination has no packages.
  ///
  /// In ar, this message translates to:
  /// **'ما في باقات لهاي الوجهة حالياً'**
  String get packagesEmpty;

  /// Heading over the regional and global plans that also cover the country (02, Stitch: "باقات إقليمية بتشمل تركيا").
  ///
  /// In ar, this message translates to:
  /// **'باقات إقليمية بتشمل {country}'**
  String coveringRegionsTitle(String country);

  /// Feature icon at the bottom of 02 / 03: the eSIM installs with a QR code.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت بـ QR'**
  String get packagesFeatureQr;

  /// Feature icon at the bottom of 02 / 03: WhatsApp support around the clock.
  ///
  /// In ar, this message translates to:
  /// **'دعم واتساب 24/7'**
  String get packagesFeatureSupport;

  /// Feature icon at the bottom of 02 / 03: turn the eSIM on when you land.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل أول ما توصل'**
  String get packagesFeatureArrival;

  /// Region / global page (03): the button that opens the covered-countries sheet, and that sheet's title (Stitch: "الدول المشمولة (34)").
  ///
  /// In ar, this message translates to:
  /// **'الدول المشمولة ({count})'**
  String coveredCountriesTitle(int count);

  /// Placeholder of the search field in the covered-countries sheet (03).
  ///
  /// In ar, this message translates to:
  /// **'دوّر على دولة'**
  String get coveredCountriesSearchHint;

  /// Covered-countries sheet (03) when the search matches no country.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا دولة بهالاسم'**
  String get coveredCountriesNoResults;

  /// Info note at the bottom of the covered-countries sheet (03): one eSIM works as you cross borders.
  ///
  /// In ar, this message translates to:
  /// **'الشريحة بتتحوّل على شبكة الدولة تلقائياً لما تنتقل بين الدول'**
  String get coveredCountriesNote;

  /// Title of the device check (09): this phone's eSIM support and the supported-devices list.
  ///
  /// In ar, this message translates to:
  /// **'فحص توافق الجهاز'**
  String get deviceCheckTitle;

  /// Device check (09): line under the top bar.
  ///
  /// In ar, this message translates to:
  /// **'تأكد إنه الجهاز بيدعم eSIM قبل ما تشتري'**
  String get deviceCheckSubtitle;

  /// Device check (09): label of this phone's card.
  ///
  /// In ar, this message translates to:
  /// **'جهازك الحالي'**
  String get deviceCheckCurrentDevice;

  /// Device check (09): this phone's card when the phone doesn't report its model.
  ///
  /// In ar, this message translates to:
  /// **'موبايلك'**
  String get deviceCheckThisPhone;

  /// Device check (09): read by screen readers while this phone is being checked.
  ///
  /// In ar, this message translates to:
  /// **'بنفحص جهازك'**
  String get deviceCheckChecking;

  /// Device check (09): badge on this phone's card, supported.
  ///
  /// In ar, this message translates to:
  /// **'بيدعم eSIM'**
  String get deviceCheckBadgeSupported;

  /// Device check (09): badge on this phone's card, not supported.
  ///
  /// In ar, this message translates to:
  /// **'ما بيدعم eSIM'**
  String get deviceCheckBadgeUnsupported;

  /// Device check (09): small link on this phone's card when support depends on the version; opens the 09.3 sheet.
  ///
  /// In ar, this message translates to:
  /// **'ليش؟'**
  String get deviceCheckWhy;

  /// Device check (09): neutral card when this phone's model matches nothing.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نتأكد من جهازك'**
  String get deviceCheckUnknownTitle;

  /// Device check (09): text of the unknown card. {code} is *#06#, shown LTR.
  ///
  /// In ar, this message translates to:
  /// **'دوّر على موديل جهازك بالقائمة، أو اطلب {code} من تطبيق الاتصال: إذا طلع رقم EID فجهازك بيدعم eSIM.'**
  String deviceCheckUnknownBody(String code);

  /// Device check (09): button of the unknown card; focuses the search.
  ///
  /// In ar, this message translates to:
  /// **'دوّر على جهازك'**
  String get deviceCheckFindMyPhone;

  /// Device check (09): search field hint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن موديل الجهاز، مثلاً Galaxy S23'**
  String get deviceCheckSearchHint;

  /// Device check (09): the brand chip that shows every brand.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get deviceCheckAllBrands;

  /// Device check (09): end of a brand's heading when only its popular phones show.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جهاز شائع واحد} =2{جهازين شائعين} few{{count} أجهزة شائعة} other{{count} جهاز شائع}}'**
  String deviceCheckPopularCount(int count);

  /// Device check (09): end of a brand's heading when all its phones show.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جهاز واحد} =2{جهازين} few{{count} أجهزة} other{{count} جهاز}}'**
  String deviceCheckDevicesCount(int count);

  /// Device check (09): under a brand's popular phones; shows all the brand's phones.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل'**
  String get deviceCheckShowAll;

  /// Device check (09): tag on the list row of this phone's model.
  ///
  /// In ar, this message translates to:
  /// **'جهازك'**
  String get deviceCheckYourDevice;

  /// Device check (09): second line of a row whose support depends on the version.
  ///
  /// In ar, this message translates to:
  /// **'حسب بلد الشراء'**
  String get deviceCheckRowVaries;

  /// Device check (09): second line of a row that doesn't support eSIM.
  ///
  /// In ar, this message translates to:
  /// **'ما بيدعم eSIM'**
  String get deviceCheckRowUnsupported;

  /// Device check (09): read by screen readers after a supported row's name.
  ///
  /// In ar, this message translates to:
  /// **'بيدعم eSIM'**
  String get deviceCheckRowSupportedSemantics;

  /// Device check (09): empty search result.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا هالموديل'**
  String get deviceCheckNoResultsTitle;

  /// Device check (09): under the empty search result.
  ///
  /// In ar, this message translates to:
  /// **'جرّب كلمات أبسط، أو افحص جهازك بكود الاتصال تحت.'**
  String get deviceCheckNoResultsSubtitle;

  /// Device check (09): clears the search and the brand chip.
  ///
  /// In ar, this message translates to:
  /// **'عرض كل الأجهزة'**
  String get deviceCheckShowAllDevices;

  /// Device check (09): title of the *#06# card at the bottom.
  ///
  /// In ar, this message translates to:
  /// **'طريقة أكيدة للفحص'**
  String get deviceCheckTipTitle;

  /// Device check (09): the *#06# card. {code} is *#06#, shown LTR in a chip; EID is highlighted.
  ///
  /// In ar, this message translates to:
  /// **'اطلب {code} من تطبيق الاتصال، إذا ظهر رقم EID فجهازك بيدعم eSIM'**
  String deviceCheckTipBody(String code);

  /// Device check (09): WhatsApp message prefilled from this screen and its sheets.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، بدي أتأكد إذا جهازي بيدعم eSIM.'**
  String get deviceCheckSupportMessage;

  /// Supported sheet (09.1) title.
  ///
  /// In ar, this message translates to:
  /// **'{device} بيدعم eSIM'**
  String deviceSheetSupportedTitle(String device);

  /// Supported sheet (09.1) subtitle.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تشتري وتثبّت شريحتك بدون مشاكل'**
  String get deviceSheetSupportedSubtitle;

  /// Supported sheet (09.1): the tip with a check mark.
  ///
  /// In ar, this message translates to:
  /// **'خلّي الجهاز متصل بالإنترنت وقت التثبيت'**
  String get deviceSheetSupportedTip;

  /// Supported sheet (09.1): goes to the Store.
  ///
  /// In ar, this message translates to:
  /// **'تصفّح الباقات'**
  String get deviceSheetBrowsePackages;

  /// Result sheets (09.1–09.3): closes the sheet and focuses the search.
  ///
  /// In ar, this message translates to:
  /// **'فحص جهاز ثاني'**
  String get deviceSheetCheckAnother;

  /// Not supported sheet (09.2) title.
  ///
  /// In ar, this message translates to:
  /// **'{device} ما بيدعم eSIM'**
  String deviceSheetUnsupportedTitle(String device);

  /// Not supported sheet (09.2) subtitle.
  ///
  /// In ar, this message translates to:
  /// **'للأسف هالجهاز ما فيه خاصية الشريحة الإلكترونية'**
  String get deviceSheetUnsupportedSubtitle;

  /// Not supported sheet (09.2): the info card.
  ///
  /// In ar, this message translates to:
  /// **'إذا عندك جهاز ثاني بيدعم eSIM، بتقدر تشتري الشريحة وتثبتها عليه'**
  String get deviceSheetUnsupportedTip;

  /// Varies sheet (09.3) title.
  ///
  /// In ar, this message translates to:
  /// **'{device}: حسب النسخة'**
  String deviceSheetVariesTitle(String device);

  /// Varies sheet (09.3) subtitle.
  ///
  /// In ar, this message translates to:
  /// **'في نسخ من هالجهاز بتدعم eSIM ونسخ ما بتدعم'**
  String get deviceSheetVariesSubtitle;

  /// Varies sheet (09.3): first numbered tip. {code} is *#06#, shown LTR.
  ///
  /// In ar, this message translates to:
  /// **'اطلب {code} من تطبيق الاتصال، إذا طلع رقم EID فجهازك بيدعم eSIM'**
  String deviceSheetVariesTipDial(String code);

  /// Varies sheet (09.3): second numbered tip.
  ///
  /// In ar, this message translates to:
  /// **'أو افتح تطبيق جوروم على نفس الجهاز وبنفحصه تلقائياً'**
  String get deviceSheetVariesTipApp;

  /// In-app web view when the page can't load (10.4b, Stitch: "ما قدرنا نفتح الصفحة"). The message under it is errorOfflineMessage.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح الصفحة'**
  String get webViewErrorTitle;

  /// Phone field hint (10, 10.1, 10.2, 11.2). Latin digits in both languages.
  ///
  /// In ar, this message translates to:
  /// **'7X XXX XXXX'**
  String get phoneHint;

  /// Screen-reader label of the fixed +962 block of the phone field.
  ///
  /// In ar, this message translates to:
  /// **'الأردن +962'**
  String get phoneCountryJordan;

  /// Chip next to the read-only, verified phone (11.2, Stitch: "موثّق").
  ///
  /// In ar, this message translates to:
  /// **'موثّق'**
  String get phoneVerified;

  /// Phone field error when the number isn't a complete Jordanian mobile.
  ///
  /// In ar, this message translates to:
  /// **'دخّل رقم موبايل أردني صحيح، مثل 79 123 4567'**
  String get phoneInvalid;

  /// Phone field error after a tap on the form's button with the field empty (10, 10.1, 10.2).
  ///
  /// In ar, this message translates to:
  /// **'اكتب رقم موبايلك'**
  String get phoneRequired;

  /// Password field error after a tap on the form's button with the field empty (10, 10.1).
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر'**
  String get passwordRequired;

  /// New password field error after a tap on Save with the field empty (10.3, 11.4).
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر الجديدة'**
  String get passwordNewRequired;

  /// Current password field error after a tap on Save with the field empty (11.4).
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر الحالية'**
  String get passwordCurrentRequired;

  /// Password field error after a tap on the form's button with a password that breaks the rules (10.1, 10.3, 11.4).
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر لازم تكون 8 أحرف على الأقل وفيها رقم'**
  String get passwordTooWeak;

  /// Confirm field error after a tap on the form's button with the field empty (10.1, 10.3, 11.4).
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر مرة ثانية للتأكيد'**
  String get passwordConfirmRequired;

  /// Name field error after a tap on "إنشاء حساب" with the field empty (10.1).
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسمك الكامل'**
  String get registerNameRequired;

  /// Name field error after a tap on "إنشاء حساب" with a one-character name (10.1).
  ///
  /// In ar, this message translates to:
  /// **'الاسم لازم يكون حرفين على الأقل'**
  String get registerNameTooShort;

  /// Name field error after a tap on "إنشاء حساب" with a name over 100 characters (10.1).
  ///
  /// In ar, this message translates to:
  /// **'الاسم طويل، خلّيه 100 حرف أو أقل'**
  String get registerNameTooLong;

  /// Under the terms checkbox, in red, after a tap on "إنشاء حساب" with the box unticked (10.1).
  ///
  /// In ar, this message translates to:
  /// **'لازم توافق على الشروط والأحكام عشان تكمّل'**
  String get registerTermsRequired;

  /// Under the code boxes after a tap on Confirm with fewer than 6 digits (10.1.2).
  ///
  /// In ar, this message translates to:
  /// **'دخّل الرمز كامل، 6 أرقام'**
  String get verifyCodeIncomplete;

  /// Password field hint (10.1, 10.3, Stitch: "8 أحرف على الأقل").
  ///
  /// In ar, this message translates to:
  /// **'8 أحرف على الأقل'**
  String get passwordHint;

  /// Password strength level (10.3).
  ///
  /// In ar, this message translates to:
  /// **'ضعيفة'**
  String get passwordStrengthWeak;

  /// Password strength level (10.3).
  ///
  /// In ar, this message translates to:
  /// **'متوسطة'**
  String get passwordStrengthMedium;

  /// Password strength level (10.3).
  ///
  /// In ar, this message translates to:
  /// **'قوية'**
  String get passwordStrengthStrong;

  /// Tip at the end of the strength row, weak.
  ///
  /// In ar, this message translates to:
  /// **'زيد أرقام وأحرف كبيرة ورموز عشان تصير أقوى'**
  String get passwordStrengthWeakTip;

  /// Tip at the end of the strength row, medium.
  ///
  /// In ar, this message translates to:
  /// **'مقبولة، والرموز بتخليها أقوى'**
  String get passwordStrengthMediumTip;

  /// Tip at the end of the strength row, strong.
  ///
  /// In ar, this message translates to:
  /// **'ممتاز، كلمة سر قوية'**
  String get passwordStrengthStrongTip;

  /// Screen-reader label of the strength meter.
  ///
  /// In ar, this message translates to:
  /// **'قوة كلمة السر: {level}'**
  String passwordStrengthLabel(String level);

  /// Under the confirm field when both passwords match (10.1, 10.3, 11.4).
  ///
  /// In ar, this message translates to:
  /// **'كلمتين السر متطابقات'**
  String get passwordsMatch;

  /// Under the confirm field when the passwords differ.
  ///
  /// In ar, this message translates to:
  /// **'كلمتين السر مش متطابقات'**
  String get passwordsDontMatch;

  /// Caption above the password rule chips (10.3).
  ///
  /// In ar, this message translates to:
  /// **'شروط كلمة السر:'**
  String get passwordRulesTitle;

  /// The password rule chip (PLAN §3: at least 8 characters including a number).
  ///
  /// In ar, this message translates to:
  /// **'8 أحرف على الأقل وفيها رقم'**
  String get passwordRuleLengthNumber;

  /// Login (10) title, Stitch: "أهلاً فيك من جديد".
  ///
  /// In ar, this message translates to:
  /// **'أهلاً فيك من جديد'**
  String get loginTitle;

  /// Under the login title.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخولك عشان توصل لشرائحك'**
  String get loginSubtitle;

  /// Phone field label (10, 10.1, 10.2, 11.2).
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get phoneLabel;

  /// Password field label and the login hint (10).
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر'**
  String get passwordLabel;

  /// Link to 10.2 on login.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة السر؟'**
  String get loginForgotPassword;

  /// Before the create-account link on login.
  ///
  /// In ar, this message translates to:
  /// **'ما عندك حساب؟'**
  String get loginNoAccount;

  /// Link to sign-up (10.1) on login.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حساب جديد'**
  String get loginCreateAccount;

  /// Start of the login legal line; followed by legalTerms, loginTermsAnd, legalPrivacy. Keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'بتسجيلك بتوافق على '**
  String get loginTermsPrefix;

  /// Between the two legal links on login. Keep the spaces.
  ///
  /// In ar, this message translates to:
  /// **' و'**
  String get loginTermsAnd;

  /// Link to the terms (10.4).
  ///
  /// In ar, this message translates to:
  /// **'الشروط'**
  String get legalTerms;

  /// Link to the privacy policy (10.4a).
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get legalPrivacy;

  /// Inline error for 401 invalid_credentials (API.md §4.4).
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو كلمة السر غلط'**
  String get loginInvalidCredentials;

  /// 429 too_many_attempts, with the minutes left from data.retry_after.
  ///
  /// In ar, this message translates to:
  /// **'حاولت كثير. جرّب كمان {minutes, plural, =1{دقيقة} =2{دقيقتين} few{{minutes} دقايق} other{{minutes} دقيقة}}'**
  String loginLocked(int minutes);

  /// 403 account_suspended when the server sent no message.
  ///
  /// In ar, this message translates to:
  /// **'حسابك موقوف. تواصل معنا على واتساب.'**
  String get loginSuspendedFallback;

  /// Screen-reader label of the language pill: the language it switches to.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageSwitchLabel;

  /// Sign-up (10.1) title, Stitch: "أنشئ حسابك".
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حسابك'**
  String get registerTitle;

  /// Under the sign-up title.
  ///
  /// In ar, this message translates to:
  /// **'خطوة وحدة وبتكون جاهز لرحلتك الجاية'**
  String get registerSubtitle;

  /// Name field label (10.1).
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل'**
  String get registerNameLabel;

  /// Name field placeholder (10.1).
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: عمر أحمد'**
  String get registerNameHint;

  /// Email field label (10.1).
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get registerEmailLabel;

  /// At the end of a field's label row when it may be left empty (the email on 10.1 and 11.2).
  ///
  /// In ar, this message translates to:
  /// **'اختياري'**
  String get fieldOptional;

  /// Email field placeholder (10.1). Kept in Latin letters.
  ///
  /// In ar, this message translates to:
  /// **'name@example.com'**
  String get registerEmailHint;

  /// Shown under the email once it's typed and isn't a valid address.
  ///
  /// In ar, this message translates to:
  /// **'الإيميل مش صحيح'**
  String get registerEmailInvalid;

  /// Helper under the phone field (10.1), with the WhatsApp logo.
  ///
  /// In ar, this message translates to:
  /// **'على هالرقم بتوصلك الشريحة عبر واتساب'**
  String get registerPhoneHelper;

  /// Confirm-password field label (10.1).
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة السر'**
  String get registerConfirmLabel;

  /// Confirm-password placeholder (10.1).
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر مرة ثانية'**
  String get registerConfirmHint;

  /// Start of the terms checkbox label; followed by registerTermsLink, registerTermsAnd, legalPrivacy. Keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'بوافق على '**
  String get registerTermsPrefix;

  /// Terms link in the sign-up checkbox label (10.4).
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get registerTermsLink;

  /// Between the two links of the terms checkbox label. Keep the spaces.
  ///
  /// In ar, this message translates to:
  /// **' و'**
  String get registerTermsAnd;

  /// Screen-reader label of the terms checkbox.
  ///
  /// In ar, this message translates to:
  /// **'الموافقة على الشروط والأحكام وسياسة الخصوصية'**
  String get registerAcceptTermsLabel;

  /// Sign-up button (10.1).
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get registerSubmit;

  /// Before the login link on sign-up.
  ///
  /// In ar, this message translates to:
  /// **'عندك حساب؟'**
  String get registerHaveAccount;

  /// Link back to login (10) on sign-up.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخولك'**
  String get registerLoginLink;

  /// 409 phone_taken under the phone field (API.md §4.1, §4.3), above registerPhoneTakenLogin.
  ///
  /// In ar, this message translates to:
  /// **'عندك حساب بهالرقم'**
  String get registerPhoneTaken;

  /// Button under registerPhoneTaken: opens login (10) with the phone filled in.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخول'**
  String get registerPhoneTakenLogin;

  /// Button under the server's account_not_found message on login (10) and forgot password (10.2): opens sign-up with the phone filled in.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حساب'**
  String get accountNotFoundCreate;

  /// 404 account_not_found when the server sent no message.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا حساب بهالرقم'**
  String get accountNotFoundFallback;

  /// 409 email_taken under the email field (API.md §4.1, §4.3).
  ///
  /// In ar, this message translates to:
  /// **'هالإيميل مستخدم بحساب ثاني'**
  String get registerEmailTaken;

  /// Screen-reader label of the code boxes (10.1.2).
  ///
  /// In ar, this message translates to:
  /// **'رمز التحقق'**
  String get otpFieldLabel;

  /// Before the countdown on 10.1.2, Stitch: "إعادة الإرسال بعد 00:45". Keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال بعد '**
  String get otpResendIn;

  /// Screen-reader text of the resend countdown.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تعيد الإرسال بعد {seconds, plural, =1{ثانية} =2{ثانيتين} few{{seconds} ثواني} other{{seconds} ثانية}}'**
  String otpResendInLabel(int seconds);

  /// Resend link once the countdown ends (10.1.2).
  ///
  /// In ar, this message translates to:
  /// **'أرسل مرة ثانية'**
  String get otpResend;

  /// Link to resend the code by SMS when it went by WhatsApp (10.1.2).
  ///
  /// In ar, this message translates to:
  /// **'أرسل عبر SMS بدل واتساب'**
  String get otpSendBySms;

  /// OTP method sheet (10.1.1) title.
  ///
  /// In ar, this message translates to:
  /// **'كيف بدك يوصلك رمز التحقق؟'**
  String get otpSheetTitle;

  /// OTP method sheet: link after the phone chip, back to the form to change the number.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get otpSheetEditPhone;

  /// Screen-reader label of the Edit link on the OTP method sheet.
  ///
  /// In ar, this message translates to:
  /// **'تعديل رقم الهاتف'**
  String get otpSheetEditPhoneLabel;

  /// OTP method sheet: WhatsApp option title.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get otpChannelWhatsapp;

  /// OTP method sheet: WhatsApp option subtitle.
  ///
  /// In ar, this message translates to:
  /// **'بيوصلك حتى لو كنت برا الأردن'**
  String get otpChannelWhatsappHint;

  /// OTP method sheet: SMS option title.
  ///
  /// In ar, this message translates to:
  /// **'رسالة نصية SMS'**
  String get otpChannelSms;

  /// OTP method sheet: SMS option subtitle.
  ///
  /// In ar, this message translates to:
  /// **'بتوصلك على رقمك مباشرة'**
  String get otpChannelSmsHint;

  /// OTP method sheet: badge on the WhatsApp option.
  ///
  /// In ar, this message translates to:
  /// **'مُستحسن'**
  String get otpChannelRecommended;

  /// OTP method sheet CTA: POST /auth/otp/send.
  ///
  /// In ar, this message translates to:
  /// **'أرسل الرمز'**
  String get otpSendCode;

  /// 10.1.1b banner after 429 otp_blocked, with the minutes left until blocked_until.
  ///
  /// In ar, this message translates to:
  /// **'طلبت رموز كثير، جرّب بعد {minutes, plural, =1{دقيقة} =2{دقيقتين} few{{minutes} دقايق} other{{minutes} دقيقة}}'**
  String otpSendBlocked(int minutes);

  /// 10.1.1b banner after 429 otp_cooldown, with the seconds left from resend_cooldown.
  ///
  /// In ar, this message translates to:
  /// **'استنى شوي، بتقدر تطلب رمز جديد بعد {seconds, plural, =1{ثانية} =2{ثانيتين} few{{seconds} ثواني} other{{seconds} ثانية}}'**
  String otpSendCooldown(int seconds);

  /// OTP method sheet: 503 otp_send_failed (the SMS or WhatsApp provider failed).
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نبعتلك الرمز، جرّب كمان مرة'**
  String get otpSendFailed;

  /// Toast when the user picked WhatsApp but the server sent the code by SMS.
  ///
  /// In ar, this message translates to:
  /// **'واتساب مش متاح لهالرقم، بعتنالك الرمز SMS'**
  String get otpSentBySms;

  /// Verify OTP (10.1.2) title.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رمز التحقق'**
  String get verifyTitle;

  /// 10.1.2: the code went by WhatsApp (the channel the server used).
  ///
  /// In ar, this message translates to:
  /// **'بعتنالك رمز من 6 أرقام على واتساب'**
  String get verifySentWhatsapp;

  /// 10.1.2: the code went by SMS (the channel the server used).
  ///
  /// In ar, this message translates to:
  /// **'بعتنالك رمز من 6 أرقام برسالة SMS'**
  String get verifySentSms;

  /// 10.1.2 CTA: POST /auth/otp/verify.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get verifyConfirm;

  /// 422 otp_invalid with data.attempts_remaining.
  ///
  /// In ar, this message translates to:
  /// **'الرمز غلط، ضايلك {attempts, plural, =1{محاولة وحدة} =2{محاولتين} few{{attempts} محاولات} other{{attempts} محاولة}}'**
  String verifyInvalidAttempts(int attempts);

  /// 422 otp_invalid without attempts_remaining.
  ///
  /// In ar, this message translates to:
  /// **'الرمز غلط، جرّب مرة ثانية'**
  String get verifyInvalid;

  /// 422 otp_expired: offer a resend.
  ///
  /// In ar, this message translates to:
  /// **'خلص وقت الرمز. اطلب رمز جديد'**
  String get verifyExpired;

  /// 429 otp_max_attempts: a new code is required.
  ///
  /// In ar, this message translates to:
  /// **'غلطت بالرمز كثير. اطلب رمز جديد'**
  String get verifyMaxAttempts;

  /// Toast after 404 otp_not_found, back to the start of the flow.
  ///
  /// In ar, this message translates to:
  /// **'ما في رمز فعّال لهالرقم. اطلب رمز جديد'**
  String get verifyCodeGone;

  /// Toast after a successful resend on 10.1.2.
  ///
  /// In ar, this message translates to:
  /// **'بعتنالك رمز جديد'**
  String get verifyResent;

  /// Toast when 10.1.2 opens without the sign-up form in memory (for example after an app restart) and goes back to 10.1.
  ///
  /// In ar, this message translates to:
  /// **'عبّي بياناتك مرة ثانية لو سمحت'**
  String get verifyStartAgain;

  /// Title of the WhatsApp help row on 10.2 and 10.3.
  ///
  /// In ar, this message translates to:
  /// **'محتاج مساعدة؟'**
  String get whatsappHelpTitle;

  /// Subtitle of the WhatsApp help row on 10.2 and 10.3.
  ///
  /// In ar, this message translates to:
  /// **'فريقنا متاح 24/7 على واتساب'**
  String get whatsappHelpSubtitle;

  /// 10.2 title.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة السر؟'**
  String get forgotTitle;

  /// 10.2 subtitle under the title.
  ///
  /// In ar, this message translates to:
  /// **'دخّل رقم هاتفك وبنبعتلك رمز تحقق'**
  String get forgotSubtitle;

  /// 10.2 button: opens the OTP method sheet.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get forgotContinue;

  /// 10.2 link back to login (10).
  ///
  /// In ar, this message translates to:
  /// **'رجوع لتسجيل الدخول'**
  String get forgotBackToLogin;

  /// 10.3 title.
  ///
  /// In ar, this message translates to:
  /// **'كلمة سر جديدة'**
  String get resetTitle;

  /// 10.3 subtitle under the title.
  ///
  /// In ar, this message translates to:
  /// **'اختار كلمة سر قوية ما استخدمتها قبل'**
  String get resetSubtitle;

  /// 10.3 label of the new password field.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الجديدة'**
  String get resetPasswordLabel;

  /// 10.3 button: saves the new password and signs in.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كلمة السر'**
  String get resetSave;

  /// Toast once the new password is saved (the user is signed in).
  ///
  /// In ar, this message translates to:
  /// **'انحفظت كلمة السر الجديدة'**
  String get resetSaved;

  /// Toast on 10.2 when the server refused the reset token (invalid_reset_token: wrong, used or older than 15 minutes).
  ///
  /// In ar, this message translates to:
  /// **'خلصت مهلة تغيير كلمة السر، اطلب رمز جديد'**
  String get resetTokenGone;

  /// Toast when 10.3 opens without a reset token in memory (for example after an app restart) and goes back to 10.2.
  ///
  /// In ar, this message translates to:
  /// **'اطلب رمز تحقق جديد عشان تغيّر كلمة السر'**
  String get resetStartAgain;

  /// Title of the Terms web view (10.4). The Privacy one (10.4a) uses legalPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get legalTermsTitle;

  /// Button that copies a value (CopyRow, 04b).
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get copyAction;

  /// The copy button right after copying.
  ///
  /// In ar, this message translates to:
  /// **'انتسخ'**
  String get copiedShort;

  /// Toast after copying a value.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ'**
  String get copiedToast;

  /// Screen-reader label of a CopyRow.
  ///
  /// In ar, this message translates to:
  /// **'{label}: {value}، اكبس للنسخ'**
  String copyValueSemantics(String label, String value);

  /// Second line of the unsupported device row on checkout (04a).
  ///
  /// In ar, this message translates to:
  /// **'تأكد إنك بتشتري لجهاز ثاني بيدعم eSIM'**
  String get checkoutDeviceUnsupportedHint;

  /// Second line of the unknown device row on checkout.
  ///
  /// In ar, this message translates to:
  /// **'تأكد إن الجهاز اللي رح تركّب عليه الشريحة بيدعم eSIM'**
  String get checkoutDeviceUnknownHint;

  /// Required checkbox on checkout (04) before Pay now. Ticked only when the device check says supported.
  ///
  /// In ar, this message translates to:
  /// **'جهازي بيدعم eSIM'**
  String get checkoutEsimConfirm;

  /// Link after the eSIM checkbox on checkout; opens the device check (09).
  ///
  /// In ar, this message translates to:
  /// **'شو يعني؟'**
  String get checkoutEsimConfirmWhat;

  /// Sheet on checkout when Pay now is tapped with the eSIM box unticked: title.
  ///
  /// In ar, this message translates to:
  /// **'تأكد إنه موبايلك بيدعم eSIM'**
  String get checkoutEsimSheetTitle;

  /// Sheet on checkout when Pay now is tapped with the eSIM box unticked: the one line under the title.
  ///
  /// In ar, this message translates to:
  /// **'الشريحة الإلكترونية بتشتغل بس على الأجهزة اللي بتدعم eSIM.'**
  String get checkoutEsimSheetBody;

  /// Primary button of that sheet: ticks the eSIM box and pays.
  ///
  /// In ar, this message translates to:
  /// **'موبايلي بيدعم، كمّل الدفع'**
  String get checkoutEsimSheetConfirm;

  /// Secondary button of that sheet: opens the device check (09).
  ///
  /// In ar, this message translates to:
  /// **'افحص موبايلي'**
  String get checkoutEsimSheetCheck;

  /// Checkout (04) top bar.
  ///
  /// In ar, this message translates to:
  /// **'الدفع'**
  String get checkoutTitle;

  /// Order summary link back to the package page.
  ///
  /// In ar, this message translates to:
  /// **'تغيير'**
  String get checkoutChange;

  /// Order summary note: the eSIM is data only.
  ///
  /// In ar, this message translates to:
  /// **'إنترنت فقط، بدون رقم أو مكالمات'**
  String get checkoutDataOnly;

  /// Heading above the read-only WhatsApp number.
  ///
  /// In ar, this message translates to:
  /// **'وين نبعتلك الشريحة؟'**
  String get checkoutDeliveryTitle;

  /// Label of the read-only WhatsApp number.
  ///
  /// In ar, this message translates to:
  /// **'رقم واتساب'**
  String get checkoutWhatsappLabel;

  /// Helper under the WhatsApp number.
  ///
  /// In ar, this message translates to:
  /// **'رح نبعتلك الشريحة وخطوات التثبيت على واتساب'**
  String get checkoutWhatsappHelper;

  /// Heading above the payment methods.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الدفع'**
  String get checkoutPaymentTitle;

  /// Second line of the CliQ card.
  ///
  /// In ar, this message translates to:
  /// **'تحويل فوري من تطبيق بنكك'**
  String get checkoutCliqSubtitle;

  /// Badge on a payment method with a discount.
  ///
  /// In ar, this message translates to:
  /// **'خصم {percent}%'**
  String checkoutMethodDiscount(String percent);

  /// Price summary: price before discounts.
  ///
  /// In ar, this message translates to:
  /// **'سعر الباقة'**
  String get checkoutPackagePrice;

  /// Price summary: the package's own discount.
  ///
  /// In ar, this message translates to:
  /// **'خصم الباقة'**
  String get checkoutPackageDiscount;

  /// Price summary: the promo code discount.
  ///
  /// In ar, this message translates to:
  /// **'خصم الكود'**
  String get checkoutCouponDiscount;

  /// Price summary: the CliQ discount.
  ///
  /// In ar, this message translates to:
  /// **'خصم الدفع بـ CliQ'**
  String get checkoutPaymentDiscount;

  /// Price summary total.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي'**
  String get checkoutTotal;

  /// Checkout CTA.
  ///
  /// In ar, this message translates to:
  /// **'ادفع الآن'**
  String get checkoutPayNow;

  /// Checkout CTA while the order is created.
  ///
  /// In ar, this message translates to:
  /// **'عم نجهّز طلبك...'**
  String get checkoutPaying;

  /// Checkout CTA once the CliQ order exists.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الطلب'**
  String get checkoutCompleteOrder;

  /// Footnote under the checkout CTA: payment happens in the bank app, not in Jawroam.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بيتم من تطبيق بنكك عبر CliQ'**
  String get checkoutCliqFootnote;

  /// unavailable_reason cliq_unavailable.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بـ CliQ مش متاح هلأ. جرّب بعد شوي أو تواصل معنا على واتساب.'**
  String get cliqUnavailableUnavailable;

  /// unavailable_reason cliq_jordan_only.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بـ CliQ متاح بس للحسابات برقم أردني.'**
  String get cliqUnavailableJordanOnly;

  /// unavailable_reason package_not_supported.
  ///
  /// In ar, this message translates to:
  /// **'هالباقة ما بتنفع تندفع بـ CliQ.'**
  String get cliqUnavailablePackage;

  /// unavailable_reason cliq_disabled.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بـ CliQ موقّف على حسابك. تواصل معنا على واتساب.'**
  String get cliqUnavailableDisabled;

  /// unavailable_reason cliq_daily_limit. The limit is an admin setting: never name a number.
  ///
  /// In ar, this message translates to:
  /// **'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.'**
  String get cliqUnavailableDailyLimit;

  /// An unavailable_reason the app doesn't know.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بـ CliQ مش متاح لهالطلب.'**
  String get cliqUnavailableOther;

  /// Checkout when no payment method can be used.
  ///
  /// In ar, this message translates to:
  /// **'ما في طريقة دفع متاحة'**
  String get checkoutNoMethodTitle;

  /// Under the no-method title, and on the WhatsApp card.
  ///
  /// In ar, this message translates to:
  /// **'تواصل معنا على واتساب وبنساعدك تكمّل طلبك.'**
  String get checkoutNoMethodSubtitle;

  /// WhatsApp message prefilled when no method is available.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، بدي أشتري {package} وما قدرت أدفع.'**
  String checkoutNoMethodMessage(String package);

  /// Checkout for a package that no longer exists.
  ///
  /// In ar, this message translates to:
  /// **'هالباقة ما عادت متاحة'**
  String get checkoutPackageGoneTitle;

  /// Under the package-gone title.
  ///
  /// In ar, this message translates to:
  /// **'اختار باقة ثانية من المتجر.'**
  String get checkoutPackageGoneSubtitle;

  /// Checkout when the link's package or days are refused.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح هالباقة'**
  String get checkoutBadRequestTitle;

  /// Under the bad-request title.
  ///
  /// In ar, this message translates to:
  /// **'ارجع للباقة واختارها من جديد.'**
  String get checkoutBadRequestSubtitle;

  /// Button to the Store.
  ///
  /// In ar, this message translates to:
  /// **'ارجع للمتجر'**
  String get checkoutBackToStore;

  /// Button back to the package page.
  ///
  /// In ar, this message translates to:
  /// **'ارجع للباقة'**
  String get checkoutBackToPackage;

  /// Collapsed promo-code row on checkout (04).
  ///
  /// In ar, this message translates to:
  /// **'عندك كود خصم؟'**
  String get promoTitle;

  /// Placeholder of the promo-code field.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الكود'**
  String get promoHint;

  /// Button that applies the promo code.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get promoApply;

  /// Removes the applied promo code.
  ///
  /// In ar, this message translates to:
  /// **'إزالة'**
  String get promoRemove;

  /// Line next to the applied code chip.
  ///
  /// In ar, this message translates to:
  /// **'تم تطبيق الكود'**
  String get promoApplied;

  /// Screen reader label of the applied code.
  ///
  /// In ar, this message translates to:
  /// **'كود الخصم {code} مطبّق'**
  String promoAppliedSemantics(String code);

  /// Under an applied code when the minimum price cut its saving.
  ///
  /// In ar, this message translates to:
  /// **'الخصم أقل من نسبة الكود لأن السعر وصل لأقل حد.'**
  String get promoReducedByFloor;

  /// coupon_invalid.
  ///
  /// In ar, this message translates to:
  /// **'هالكود مش صحيح.'**
  String get couponInvalid;

  /// coupon_expired.
  ///
  /// In ar, this message translates to:
  /// **'هالكود انتهت صلاحيته.'**
  String get couponExpired;

  /// coupon_used_up.
  ///
  /// In ar, this message translates to:
  /// **'هالكود خلص، انستخدم لآخر مرة. بتقدر تكمّل بدونه.'**
  String get couponUsedUp;

  /// coupon_customer_limit.
  ///
  /// In ar, this message translates to:
  /// **'استخدمت هالكود قبل، وما بتقدر تستخدمه كمان مرة. بتقدر تكمّل بدونه.'**
  String get couponCustomerLimit;

  /// coupon_not_for_package.
  ///
  /// In ar, this message translates to:
  /// **'هالكود ما بزبط مع هالباقة.'**
  String get couponNotForPackage;

  /// coupon_not_for_payment_method.
  ///
  /// In ar, this message translates to:
  /// **'هالكود ما بزبط مع الدفع بـ CliQ.'**
  String get couponNotForPaymentMethod;

  /// coupon_package_offer_better: information, not an error.
  ///
  /// In ar, this message translates to:
  /// **'خصم الباقة بوفّرلك أكثر من الكود، فخلّيناه.'**
  String get couponPackageOfferBetter;

  /// coupon_no_saving: information, not an error.
  ///
  /// In ar, this message translates to:
  /// **'هالكود ما بوفّرلك إشي على هالسعر.'**
  String get couponNoSaving;

  /// coupon_below_minimum_price: information, not an error.
  ///
  /// In ar, this message translates to:
  /// **'السعر وصل لأقل حد، فما ضل مجال لخصم الكود.'**
  String get couponBelowMinimumPrice;

  /// A coupon reason this app version doesn't know.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نستخدم هالكود.'**
  String get couponUnknown;

  /// 04b copy row: the CliQ alias to transfer to.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم (CliQ Alias)'**
  String get cliqAliasLabel;

  /// 04b copy row: the amount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get cliqAmountLabel;

  /// 04b: under the amount.
  ///
  /// In ar, this message translates to:
  /// **'حوّل المبلغ بالزبط'**
  String get cliqAmountHelper;

  /// 04b guide, step 1.
  ///
  /// In ar, this message translates to:
  /// **'افتح تطبيق بنكك واختار تحويل CliQ'**
  String get cliqStepOpenBank;

  /// 04b guide, step 2.
  ///
  /// In ar, this message translates to:
  /// **'حوّل المبلغ على {alias}'**
  String cliqStepTransfer(String alias);

  /// 04b guide, step 3.
  ///
  /// In ar, this message translates to:
  /// **'بعد التحويل، ارجع هون واكبس إتمام الطلب'**
  String get cliqStepComplete;

  /// 04b: the daily limit of CliQ orders (API.md §6.3). It is an admin setting: never name a number.
  ///
  /// In ar, this message translates to:
  /// **'في حد لعدد طلبات CliQ باليوم.'**
  String get cliqDailyNote;

  /// Screen reader label of the 3-step guide.
  ///
  /// In ar, this message translates to:
  /// **'خطوات الدفع بـ CliQ'**
  String get cliqGuideSemantics;

  /// POST /orders 503 currency_unavailable.
  ///
  /// In ar, this message translates to:
  /// **'الدفع مش متاح هلأ. جرّب كمان شوي.'**
  String get payErrorTryLater;

  /// POST /orders days_required or validation_failed.
  ///
  /// In ar, this message translates to:
  /// **'صار خطأ بتفاصيل الطلب. ارجع للباقة واختارها من جديد.'**
  String get payErrorBadRequest;

  /// Title of the error card after a failed Pay now.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نعمل الطلب'**
  String get payErrorTitle;

  /// Prefilled WhatsApp message after an unknown Pay now error.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، حاولت أدفع على التطبيق وما زبط.'**
  String get payErrorSupportMessage;

  /// Order payment method (API.md §2.4 payment_method = cliq).
  ///
  /// In ar, this message translates to:
  /// **'CliQ'**
  String get orderPaymentCliq;

  /// Order payment method: card.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة'**
  String get orderPaymentCard;

  /// Order payment method: placed by an agent.
  ///
  /// In ar, this message translates to:
  /// **'عن طريق وكيل'**
  String get orderPaymentAgent;

  /// Order payment method the app doesn't know.
  ///
  /// In ar, this message translates to:
  /// **'طريقة دفع ثانية'**
  String get orderPaymentOther;

  /// Title of the install card (11.1.1b, 11.1.1c).
  ///
  /// In ar, this message translates to:
  /// **'التثبيت'**
  String get installTitle;

  /// Title of the install card on 06a.
  ///
  /// In ar, this message translates to:
  /// **'ثبّت الشريحة هلأ'**
  String get installNowTitle;

  /// Line under the 06a install card title.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتها قبل ما تسافر وإنت متصل بالإنترنت'**
  String get installNowSubtitle;

  /// Install card: followed by the user's phone (LTR).
  ///
  /// In ar, this message translates to:
  /// **'انبعتت الشريحة على واتساب'**
  String get installDelivered;

  /// Quick install button (opens the platform's one-tap install link).
  ///
  /// In ar, this message translates to:
  /// **'تثبيت سريع'**
  String get installQuick;

  /// Note under Quick install when the QR is shown below it.
  ///
  /// In ar, this message translates to:
  /// **'بعض الأجهزة ما بتدعم التثبيت السريع، استخدم رمز QR تحت'**
  String get installQuickHint;

  /// Note under Quick install on 06a.
  ///
  /// In ar, this message translates to:
  /// **'بعض الأجهزة ما بتدعم التثبيت السريع، استخدم رمز QR'**
  String get installQuickHintCompact;

  /// 06a button that opens the QR code.
  ///
  /// In ar, this message translates to:
  /// **'عرض رمز QR'**
  String get installShowQr;

  /// Divider label above the QR code.
  ///
  /// In ar, this message translates to:
  /// **'أو امسح الرمز'**
  String get installOrScan;

  /// Line under the QR code.
  ///
  /// In ar, this message translates to:
  /// **'امسح الرمز من جهاز ثاني'**
  String get installScanHint;

  /// Saves the QR code through the share sheet.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصورة'**
  String get installSaveImage;

  /// Row that opens the install guide.
  ///
  /// In ar, this message translates to:
  /// **'خطوات التثبيت'**
  String get installSteps;

  /// Second line of the install-steps row.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتها بنفسك خلال دقائق'**
  String get installStepsSubtitle;

  /// Install card on an active eSIM (11.1.1c).
  ///
  /// In ar, this message translates to:
  /// **'الشريحة مثبّتة على جهازك'**
  String get installInstalled;

  /// Reinstall warning on 11.1.1c.
  ///
  /// In ar, this message translates to:
  /// **'إذا حذفت الشريحة، بتقدر ترجع تثبّتها بنفس الرمز على نفس الجهاز بس'**
  String get installReinstallNote;

  /// Install card while install.available is false.
  ///
  /// In ar, this message translates to:
  /// **'عم نجهّز شريحتك'**
  String get installPreparingTitle;

  /// Install card while install.available is false; the page refreshes.
  ///
  /// In ar, this message translates to:
  /// **'بيانات التثبيت رح تظهر هون لحالها أول ما تجهز.'**
  String get installPreparingSubtitle;

  /// Install card when install data is still missing after a timeout (an active eSIM without its LPA).
  ///
  /// In ar, this message translates to:
  /// **'بيانات التثبيت تأخّرت'**
  String get installLateTitle;

  /// Under installLateTitle, above the contact-us button.
  ///
  /// In ar, this message translates to:
  /// **'مش لازم تتأخر هيك. احكينا على واتساب وبنبعتلك إياها.'**
  String get installLateSubtitle;

  /// Prefilled WhatsApp message of the late install details state.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، طلبي رقم {orderNumber} شغّال بس بيانات التثبيت (رمز QR) مش ظاهرة.'**
  String installLateSupportMessage(String orderNumber);

  /// Toast when the quick-install link can't be opened.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح التثبيت السريع. استخدم رمز QR.'**
  String get installOpenFailed;

  /// Toast when the QR image can't be rendered or shared.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجهّز الصورة. جرّب مرة ثانية.'**
  String get installSaveFailed;

  /// Tooltip of the share button on the install card.
  ///
  /// In ar, this message translates to:
  /// **'شارك رابط التثبيت'**
  String get installShareLink;

  /// Toast when the share sheet can't open.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نفتح المشاركة. جرّب مرة ثانية.'**
  String get installShareFailed;

  /// Text shared with the install page link (install.share_url).
  ///
  /// In ar, this message translates to:
  /// **'رابط تثبيت شريحة جوروم: {url}'**
  String installShareMessage(String url);

  /// Screen-reader label of the QR code.
  ///
  /// In ar, this message translates to:
  /// **'رمز QR لتثبيت الشريحة'**
  String get installQrSemantics;

  /// 06 title.
  ///
  /// In ar, this message translates to:
  /// **'استلمنا طلبك'**
  String get orderPendingTitle;

  /// 06 subtitle. An admin confirms CliQ transfers by hand, so no time is promised.
  ///
  /// In ar, this message translates to:
  /// **'رح نأكد طلبك أول ما يوصلنا التحويل.'**
  String get orderPendingSubtitle;

  /// 06 status chip for an awaiting_payment order.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار التأكيد'**
  String get orderAwaitingConfirmation;

  /// 06 button that opens the order details.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الطلب'**
  String get orderTrack;

  /// 06 WhatsApp support link.
  ///
  /// In ar, this message translates to:
  /// **'حوّلت وما وصلتني الشريحة؟'**
  String get orderNoEsim;

  /// Prefilled WhatsApp message from the 06 support link.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، حوّلت لطلب رقم {orderNumber} وما وصلتني الشريحة.'**
  String orderNoEsimMessage(String orderNumber);

  /// Link at the bottom of 06 and 06a.
  ///
  /// In ar, this message translates to:
  /// **'رجوع للمتجر'**
  String get orderBackToStore;

  /// 06 when the first read of the order fails.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب تفاصيل الطلب.'**
  String get orderLoadFailed;

  /// Screen-reader label of the WhatsApp phone chip on 06 and 06a.
  ///
  /// In ar, this message translates to:
  /// **'رح نبعتلك الشريحة على واتساب {phone}'**
  String orderWhatsAppChipSemantics(String phone);

  /// Screen-reader label of the order number.
  ///
  /// In ar, this message translates to:
  /// **'رقم الطلب {orderNumber}'**
  String orderNumberSemantics(String orderNumber);

  /// 06a order card row label.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الدفع'**
  String get orderMethodRowLabel;

  /// 06a order card row label.
  ///
  /// In ar, this message translates to:
  /// **'رقم الطلب'**
  String get orderNumberLabel;

  /// 06a title.
  ///
  /// In ar, this message translates to:
  /// **'تم الشراء بنجاح'**
  String get orderSuccessTitle;

  /// 06a subtitle once the install data is there.
  ///
  /// In ar, this message translates to:
  /// **'بعتنالك الشريحة وخطوات التثبيت على واتساب'**
  String get orderSuccessSubtitle;

  /// 06a subtitle while install.available is false.
  ///
  /// In ar, this message translates to:
  /// **'عم نجهّز شريحتك، ورح نبعتلك ياها على واتساب كمان'**
  String get orderSuccessPreparingSubtitle;

  /// Failure page title before the order is known, or for another status.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نكمّل طلبك'**
  String get orderFailedGenericTitle;

  /// Failure page title for a cancelled order.
  ///
  /// In ar, this message translates to:
  /// **'انلغى طلبك'**
  String get orderCancelledTitle;

  /// Failure page title for a failed order.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجهّز شريحتك'**
  String get orderFailedTitle;

  /// Failure page: cancel_reason = rejected (an admin rejected the CliQ transfer).
  ///
  /// In ar, this message translates to:
  /// **'ما وصلنا التحويل، فلغينا الطلب. إذا حوّلت المبلغ، احكي معنا على واتساب.'**
  String get orderRejectedReason;

  /// Failure page: any other cancellation.
  ///
  /// In ar, this message translates to:
  /// **'انلغى الطلب. إذا عندك أي سؤال، احكي معنا على واتساب.'**
  String get orderCancelledReason;

  /// Failure page: status = failed.
  ///
  /// In ar, this message translates to:
  /// **'صار خطأ وإحنا نجهّز شريحتك. إذا دفعت، احكي معنا على واتساب ورح نحلها.'**
  String get orderFailedReason;

  /// Failure page for a status other than cancelled or failed.
  ///
  /// In ar, this message translates to:
  /// **'إذا عندك أي سؤال عن الطلب، احكي معنا على واتساب.'**
  String get orderFailedGenericReason;

  /// WhatsApp support row on order pages.
  ///
  /// In ar, this message translates to:
  /// **'عندك مشكلة بهالطلب؟'**
  String get orderSupportTitle;

  /// WhatsApp support row on order pages.
  ///
  /// In ar, this message translates to:
  /// **'رح نبعت رقم الطلب مع رسالتك'**
  String get orderSupportSubtitle;

  /// Prefilled WhatsApp message from an order page.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، عندي سؤال عن طلب رقم {orderNumber}.'**
  String orderSupportMessage(String orderNumber);

  /// Order card action for ready and active orders (11.1).
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الشريحة'**
  String get orderActionEsimDetails;

  /// Order card action for orders awaiting payment (11.1).
  ///
  /// In ar, this message translates to:
  /// **'كمّل الدفع'**
  String get orderActionCompletePayment;

  /// Shown in place of the price of a legacy order without one.
  ///
  /// In ar, this message translates to:
  /// **'—'**
  String get orderPriceUnknown;

  /// Usage bar (11.1.1c): data used of the plan total.
  ///
  /// In ar, this message translates to:
  /// **'مستخدم {used} من {total}'**
  String usageUsedOf(String used, String total);

  /// Usage bar for unlimited plans (11.1.1c): data used over the whole plan, no total and no bar.
  ///
  /// In ar, this message translates to:
  /// **'مستخدم {used} بالمجمل'**
  String usageUsed(String used);

  /// Usage bar: data left.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {remaining}'**
  String usageLeft(String remaining);

  /// Usage bar before the first usage reading.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الاستهلاك مش متوفرة لسا'**
  String get usageUnavailable;

  /// Usage bar: when the usage was last read; time is relative or a date.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث: {time}'**
  String usageLastUpdated(String time);

  /// Relative time under a minute ago.
  ///
  /// In ar, this message translates to:
  /// **'هلأ'**
  String get relativeJustNow;

  /// Relative time in minutes.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{قبل دقيقة} =2{قبل دقيقتين} few{قبل {count} دقائق} other{قبل {count} دقيقة}}'**
  String relativeMinutesAgo(int count);

  /// Relative time in hours.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{قبل ساعة} =2{قبل ساعتين} few{قبل {count} ساعات} other{قبل {count} ساعة}}'**
  String relativeHoursAgo(int count);

  /// Title of My orders (11.1), the شرائحي tab.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي'**
  String get esimsTitle;

  /// Empty orders list (11.1a).
  ///
  /// In ar, this message translates to:
  /// **'ما عندك طلبات لسا'**
  String get esimsEmptyTitle;

  /// Empty orders list (11.1a).
  ///
  /// In ar, this message translates to:
  /// **'أول ما تشتري شريحة، بيطلع طلبك هون'**
  String get esimsEmptySubtitle;

  /// Empty orders list CTA: opens the Store tab (11.1a).
  ///
  /// In ar, this message translates to:
  /// **'تصفّح الباقات'**
  String get esimsBrowsePlans;

  /// End of the orders list when loading the next page failed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب باقي الطلبات'**
  String get esimsLoadMoreFailed;

  /// Toast when pull to refresh fails on My orders.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحدّث الطلبات، جرّب كمان شوي'**
  String get esimsRefreshFailed;

  /// Title of order details (11.1.1a/b/c).
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الطلب'**
  String get orderDetailsTitle;

  /// Status card of a processing order (11.1.1a layout).
  ///
  /// In ar, this message translates to:
  /// **'وصلنا الدفع وعم نجهّز شريحتك، ورح نبعتلك ياها على واتساب أول ما تجهز'**
  String get orderProcessingMessage;

  /// Status card of an order awaiting payment (11.1.1a).
  ///
  /// In ar, this message translates to:
  /// **'حوّل المبلغ عن طريق CliQ ورح نأكد طلبك أول ما يوصلنا التحويل'**
  String get orderAwaitingPaymentMessage;

  /// Collapses the CliQ details on 11.1.1a.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء تفاصيل الدفع'**
  String get orderHidePaymentDetails;

  /// Heading of the CliQ details opened by Complete payment (11.1.1a).
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل التحويل'**
  String get orderCliqDetailsTitle;

  /// Screen-reader label of the coupon code chip in the payment card.
  ///
  /// In ar, this message translates to:
  /// **'كود الخصم {code}'**
  String orderCouponChipSemantics(String code);

  /// Button on an install guide that opens its YouTube video.
  ///
  /// In ar, this message translates to:
  /// **'شوف الفيديو'**
  String get installStepsWatchVideo;

  /// Title when GET /tutorials returns no guides for this phone.
  ///
  /// In ar, this message translates to:
  /// **'ما في خطوات تثبيت هلّأ'**
  String get installStepsEmptyTitle;

  /// Subtitle when there are no install guides, above the WhatsApp card.
  ///
  /// In ar, this message translates to:
  /// **'فريقنا بساعدك تثبّت شريحتك خطوة بخطوة على واتساب'**
  String get installStepsEmptySubtitle;

  /// WhatsApp message prefilled from the install-steps page.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، بدي مساعدة بتثبيت الشريحة'**
  String get installStepsSupportMessage;

  /// Heading above the brand chips on the Android install-steps page.
  ///
  /// In ar, this message translates to:
  /// **'شو نوع جهازك؟'**
  String get installStepsBrandTitle;

  /// Brand chip for a phone whose brand isn't in the list: shows the general Android guides.
  ///
  /// In ar, this message translates to:
  /// **'جهازي مش موجود'**
  String get installStepsBrandNotListed;

  /// Screen-reader label of a guide image that has no alt text.
  ///
  /// In ar, this message translates to:
  /// **'صورة من الخطوات'**
  String get installStepsImage;

  /// Screen-reader hint on a guide image: tapping opens it full screen.
  ///
  /// In ar, this message translates to:
  /// **'اضغط عشان تكبّر الصورة'**
  String get installStepsImageZoomHint;

  /// Placeholder text when a guide image fails to load.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحمّل الصورة'**
  String get installStepsImageError;

  /// Second line of the failed-image placeholder; tapping it loads the image again.
  ///
  /// In ar, this message translates to:
  /// **'اضغط وجرّب كمان مرة'**
  String get installStepsImageRetry;

  /// Tooltip of the close button on the full-screen guide image.
  ///
  /// In ar, this message translates to:
  /// **'سكّر'**
  String get installStepsImageClose;

  /// 11.1.1c, expired eSIM: when the plan ended, instead of the days left.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الباقة بتاريخ {date}'**
  String orderExpiredOn(String date);

  /// 11.1.1c, when esim.can_top_up is true: opens WhatsApp support with orderTopUpMessage (API.md §2.4; top-up is on WhatsApp in v1).
  ///
  /// In ar, this message translates to:
  /// **'اشحن الشريحة'**
  String get orderTopUp;

  /// Prefilled WhatsApp message of orderTopUp. destination is the order's destination name, plan its data and days (e.g. 5 GB • 30 يوم), orderNumber shown LTR.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، بدي أشحن شريحة {destination}، باقة {plan}، رقم الطلب {orderNumber}.'**
  String orderTopUpMessage(String destination, String plan, String orderNumber);

  /// 11.1.1c, when esim.can_top_up is false: opens the destination's packages (02 / 03).
  ///
  /// In ar, this message translates to:
  /// **'اشتري باقة جديدة'**
  String get orderBuyNewPlan;

  /// No description provided for @profileTitle.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get profileTitle;

  /// No description provided for @profileEditAccount.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الحساب'**
  String get profileEditAccount;

  /// Under the phone on Profile (11) when the customer has no email. Opens the email field of 11.2.
  ///
  /// In ar, this message translates to:
  /// **'أضف إيميل'**
  String get profileAddEmail;

  /// No description provided for @profileMenuOrders.
  ///
  /// In ar, this message translates to:
  /// **'طلباتي'**
  String get profileMenuOrders;

  /// No description provided for @profileMenuLanguage.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get profileMenuLanguage;

  /// No description provided for @profileMenuChangePassword.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة السر'**
  String get profileMenuChangePassword;

  /// حسابي (11) menu row, from Stitch `84d0db7f`; shown while `features.push_notifications` is on (decided 2026-12-22).
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get profileMenuNotifications;

  /// No description provided for @profileMenuHelp.
  ///
  /// In ar, this message translates to:
  /// **'المساعدة'**
  String get profileMenuHelp;

  /// No description provided for @profileMenuPaymentMethods.
  ///
  /// In ar, this message translates to:
  /// **'طرق الدفع المحفوظة'**
  String get profileMenuPaymentMethods;

  /// The Arabic language, always written in Arabic (11, 11.3).
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageNameArabic;

  /// The English language, always written in English (11, 11.3).
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageNameEnglish;

  /// No description provided for @profileLogout.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get profileLogout;

  /// No description provided for @profileLogoutConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'بدك تسجّل خروج؟'**
  String get profileLogoutConfirmTitle;

  /// No description provided for @profileLogoutConfirmMessage.
  ///
  /// In ar, this message translates to:
  /// **'رح تحتاج تسجّل دخولك مرة ثانية عشان تشوف طلباتك.'**
  String get profileLogoutConfirmMessage;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get profileDeleteAccount;

  /// Push explanation sheet on 06 (T-6.5), before the system prompt.
  ///
  /// In ar, this message translates to:
  /// **'بدك نخبرك لما تجهز شريحتك؟'**
  String get pushAskTitle;

  /// Push explanation sheet body.
  ///
  /// In ar, this message translates to:
  /// **'منبعتلك إشعار لما تجهز شريحتك، وإذا صار أي إشي على طلبك.'**
  String get pushAskBody;

  /// Push explanation sheet: shows the system prompt.
  ///
  /// In ar, this message translates to:
  /// **'آه، خبّروني'**
  String get pushAskYes;

  /// Push explanation sheet: asks again at the next order, at most twice in total.
  ///
  /// In ar, this message translates to:
  /// **'مش هلّق'**
  String get pushAskNotNow;

  /// حسابي Notifications row: notifications are allowed (feminine, agrees with الإشعارات). Tapping opens the phone's notification settings.
  ///
  /// In ar, this message translates to:
  /// **'شغّالة'**
  String get pushStateOn;

  /// حسابي Notifications row: notifications are off. Tapping shows the system prompt, or the phone's settings once it was shown.
  ///
  /// In ar, this message translates to:
  /// **'مطفية'**
  String get pushStateOff;

  /// Order details (11.1.1a/b) banner while the order waits for its CliQ transfer or is being prepared and notifications are off.
  ///
  /// In ar, this message translates to:
  /// **'فعّل الإشعارات عشان نخبرك أول ما تجهز شريحتك'**
  String get pushBannerMessage;

  /// Order banner button: same as the حسابي Notifications row (system prompt, or the phone's settings).
  ///
  /// In ar, this message translates to:
  /// **'فعّلها'**
  String get pushBannerAction;

  /// Order banner close button (screen readers and tooltip); the banner never comes back for that order.
  ///
  /// In ar, this message translates to:
  /// **'سكّر'**
  String get pushBannerDismiss;

  /// Android notification channel `orders` (API.md §6.6).
  ///
  /// In ar, this message translates to:
  /// **'الطلبات'**
  String get pushChannelOrders;

  /// Android channel `orders` description.
  ///
  /// In ar, this message translates to:
  /// **'لما تجهز شريحتك أو يتغيّر وضع طلبك'**
  String get pushChannelOrdersDescription;

  /// Android notification channel `usage` (data_low).
  ///
  /// In ar, this message translates to:
  /// **'الاستهلاك'**
  String get pushChannelUsage;

  /// Android channel `usage` description.
  ///
  /// In ar, this message translates to:
  /// **'لما تقرّب باقتك تخلص'**
  String get pushChannelUsageDescription;

  /// The app version at the bottom of Profile (11).
  ///
  /// In ar, this message translates to:
  /// **'جوروم • الإصدار {version}'**
  String profileVersion(String version);

  /// Step 1 of deleting the account (11): the confirm dialog.
  ///
  /// In ar, this message translates to:
  /// **'بدك تحذف حسابك؟'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmMessage.
  ///
  /// In ar, this message translates to:
  /// **'رح ينحذف حسابك وما بتقدر ترجّعه. طلباتك القديمة بتضل محفوظة عنا.'**
  String get deleteAccountConfirmMessage;

  /// No description provided for @deleteAccountContinue.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get deleteAccountContinue;

  /// Step 2 of deleting the account: the current-password dialog.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر'**
  String get deleteAccountPasswordTitle;

  /// No description provided for @deleteAccountPasswordMessage.
  ///
  /// In ar, this message translates to:
  /// **'عشان نتأكد إنه إنت، اكتب كلمة السر الحالية.'**
  String get deleteAccountPasswordMessage;

  /// No description provided for @deleteAccountPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الحالية'**
  String get deleteAccountPasswordLabel;

  /// No description provided for @deleteAccountWrongPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر غلط'**
  String get deleteAccountWrongPassword;

  /// No description provided for @deleteAccountLocked.
  ///
  /// In ar, this message translates to:
  /// **'حاولت كثير. جرّب كمان {minutes, plural, =1{دقيقة} =2{دقيقتين} few{{minutes} دقايق} other{{minutes} دقيقة}}'**
  String deleteAccountLocked(int minutes);

  /// Fallback when 409 account_has_open_orders has no server message.
  ///
  /// In ar, this message translates to:
  /// **'ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب.'**
  String get deleteAccountOpenOrders;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحذف حسابك هلأ، جرّب مرة ثانية بعد شوي'**
  String get deleteAccountFailed;

  /// No description provided for @deleteAccountSubmit.
  ///
  /// In ar, this message translates to:
  /// **'احذف حسابي'**
  String get deleteAccountSubmit;

  /// No description provided for @deleteAccountDeleting.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحذف...'**
  String get deleteAccountDeleting;

  /// No description provided for @deleteAccountDone.
  ///
  /// In ar, this message translates to:
  /// **'انحذف حسابك'**
  String get deleteAccountDone;

  /// Edit account (11.2) top bar.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الحساب'**
  String get editAccountTitle;

  /// No description provided for @editAccountNameInvalid.
  ///
  /// In ar, this message translates to:
  /// **'الاسم لازم يكون بين 2 و100 حرف'**
  String get editAccountNameInvalid;

  /// No description provided for @editAccountPhoneHelper.
  ///
  /// In ar, this message translates to:
  /// **'على هالرقم بتوصلك الشريحة عبر واتساب. ما بتقدر تغيّره.'**
  String get editAccountPhoneHelper;

  /// Before the WhatsApp link under the read-only phone (11.2).
  ///
  /// In ar, this message translates to:
  /// **'لأي مساعدة تواصل معنا على'**
  String get editAccountPhoneSupportLead;

  /// No description provided for @editAccountPhoneSupportLink.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get editAccountPhoneSupportLink;

  /// Prefilled WhatsApp message from 11.2.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، بدي أغيّر رقم الموبايل بحسابي'**
  String get editAccountPhoneSupportMessage;

  /// No description provided for @editAccountSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التغييرات'**
  String get editAccountSave;

  /// No description provided for @editAccountSaving.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحفظ...'**
  String get editAccountSaving;

  /// No description provided for @editAccountSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التغييرات'**
  String get editAccountSaved;

  /// No description provided for @editAccountFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحفظ التغييرات، جرّب مرة ثانية بعد شوي'**
  String get editAccountFailed;

  /// Dialog asking for the current password before an email change (11.2).
  ///
  /// In ar, this message translates to:
  /// **'أكّد كلمة السر'**
  String get confirmPasswordTitle;

  /// No description provided for @confirmPasswordMessage.
  ///
  /// In ar, this message translates to:
  /// **'عشان تغيّر الإيميل، اكتب كلمة السر الحالية.'**
  String get confirmPasswordMessage;

  /// No description provided for @confirmPasswordAddEmailMessage.
  ///
  /// In ar, this message translates to:
  /// **'عشان تضيف الإيميل، اكتب كلمة السر الحالية.'**
  String get confirmPasswordAddEmailMessage;

  /// No description provided for @confirmPasswordRemoveEmailMessage.
  ///
  /// In ar, this message translates to:
  /// **'رح نشيل الإيميل من حسابك. عشان تأكّد، اكتب كلمة السر الحالية.'**
  String get confirmPasswordRemoveEmailMessage;

  /// No description provided for @confirmPasswordAction.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirmPasswordAction;

  /// Change password (11.4).
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الحالية'**
  String get changePasswordCurrentLabel;

  /// No description provided for @changePasswordWrongCurrent.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الحالية غلط'**
  String get changePasswordWrongCurrent;

  /// No description provided for @changePasswordUnchanged.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الجديدة لازم تكون غير الحالية'**
  String get changePasswordUnchanged;

  /// No description provided for @changePasswordFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نغيّر كلمة السر، جرّب مرة ثانية بعد شوي'**
  String get changePasswordFailed;

  /// Success dialog after changing the password (11.4).
  ///
  /// In ar, this message translates to:
  /// **'تم التحديث بنجاح!'**
  String get changePasswordDoneTitle;

  /// No description provided for @changePasswordDoneMessage.
  ///
  /// In ar, this message translates to:
  /// **'من هلأ سجّل دخولك بكلمة السر الجديدة. ضلّيت مسجّل على هالجهاز، وطلّعناك من باقي الأجهزة.'**
  String get changePasswordDoneMessage;

  /// No description provided for @changePasswordBackToAccount.
  ///
  /// In ar, this message translates to:
  /// **'رجوع للحساب'**
  String get changePasswordBackToAccount;

  /// Help (11.6): the FAQ search field.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن سؤالك...'**
  String get helpSearchHint;

  /// No description provided for @helpGuidesTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدلة التثبيت'**
  String get helpGuidesTitle;

  /// No description provided for @helpGuideIphone.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت على iPhone'**
  String get helpGuideIphone;

  /// No description provided for @helpGuideAndroid.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت على Android'**
  String get helpGuideAndroid;

  /// No description provided for @helpGuideSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'خطوة بخطوة'**
  String get helpGuideSubtitle;

  /// No description provided for @helpFaqTitle.
  ///
  /// In ar, this message translates to:
  /// **'أسئلة شائعة'**
  String get helpFaqTitle;

  /// No description provided for @helpFaqEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا سؤال زي هيك'**
  String get helpFaqEmptyTitle;

  /// No description provided for @helpFaqEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'جرّب كلمة ثانية، أو احكينا على واتساب.'**
  String get helpFaqEmptySubtitle;

  /// Help (11.6) FAQ group. Every faq* answer must stay true for the MVP: CliQ is confirmed by hand, and top-up is done on WhatsApp (v1: no top-up checkout in the app).
  ///
  /// In ar, this message translates to:
  /// **'قبل الشراء'**
  String get faqGroupBeforeBuying;

  /// No description provided for @faqGroupInstall.
  ///
  /// In ar, this message translates to:
  /// **'التثبيت والتفعيل'**
  String get faqGroupInstall;

  /// No description provided for @faqGroupUsage.
  ///
  /// In ar, this message translates to:
  /// **'الاستخدام'**
  String get faqGroupUsage;

  /// No description provided for @faqGroupPayment.
  ///
  /// In ar, this message translates to:
  /// **'الدفع والاسترجاع'**
  String get faqGroupPayment;

  /// No description provided for @faqWhatIsEsimQ.
  ///
  /// In ar, this message translates to:
  /// **'شو هي شريحة eSIM؟'**
  String get faqWhatIsEsimQ;

  /// No description provided for @faqWhatIsEsimA.
  ///
  /// In ar, this message translates to:
  /// **'شريحة رقمية بتنزل على جهازك من غير شريحة بلاستيك. بتشتري الباقة من التطبيق، وبتوصلك الشريحة على واتساب عشان تثبّتها.'**
  String get faqWhatIsEsimA;

  /// No description provided for @faqDeviceSupportQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف بعرف إذا جهازي بيدعم eSIM؟'**
  String get faqDeviceSupportQ;

  /// No description provided for @faqDeviceSupportA.
  ///
  /// In ar, this message translates to:
  /// **'اطلب ‎*#06#‎ من شاشة الاتصال: إذا طلعلك رقم EID فجهازك بيدعمها. إذا مش متأكد احكينا على واتساب.'**
  String get faqDeviceSupportA;

  /// No description provided for @faqCallsQ.
  ///
  /// In ar, this message translates to:
  /// **'هل الشريحة فيها رقم ومكالمات؟'**
  String get faqCallsQ;

  /// No description provided for @faqCallsA.
  ///
  /// In ar, this message translates to:
  /// **'باقاتنا باقات إنترنت. رقمك الأساسي بضل على شريحتك العادية، وبتقدر تحكي وتبعث رسائل عبر تطبيقات زي واتساب.'**
  String get faqCallsA;

  /// No description provided for @faqWhenInstallQ.
  ///
  /// In ar, this message translates to:
  /// **'متى لازم أثبّت الشريحة؟'**
  String get faqWhenInstallQ;

  /// No description provided for @faqWhenInstallA.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتها قبل ما تسافر وانت على Wi-Fi ثابت. أيام الباقة بتبلّش يا من التثبيت يا من أول استخدام، حسب الباقة.'**
  String get faqWhenInstallA;

  /// No description provided for @faqNoInternetQ.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتت الشريحة بس ما في إنترنت'**
  String get faqNoInternetQ;

  /// No description provided for @faqNoInternetA.
  ///
  /// In ar, this message translates to:
  /// **'تأكد إنك مختار شريحة Jawroam لبيانات الجوال، وإنك مشغّل تجوال البيانات (Data Roaming) عليها. إذا ضلّت المشكلة احكينا على واتساب.'**
  String get faqNoInternetA;

  /// No description provided for @faqRoamingQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف بشغّل تجوال البيانات؟'**
  String get faqRoamingQ;

  /// No description provided for @faqRoamingA.
  ///
  /// In ar, this message translates to:
  /// **'من الإعدادات افتح بيانات الجوال (أو الشبكة)، اختار شريحة Jawroam، وشغّل تجوال البيانات.'**
  String get faqRoamingA;

  /// No description provided for @faqUsageQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف بعرف قديش ضايلي إنترنت؟'**
  String get faqUsageQ;

  /// No description provided for @faqUsageA.
  ///
  /// In ar, this message translates to:
  /// **'من تبويب «شرائحي» افتح الشريحة، وبتشوف قديش استهلكت وقديش ضايلك.'**
  String get faqUsageA;

  /// No description provided for @faqRanOutQ.
  ///
  /// In ar, this message translates to:
  /// **'خلصت باقتي، شو بعمل؟'**
  String get faqRanOutQ;

  /// No description provided for @faqRanOutA.
  ///
  /// In ar, this message translates to:
  /// **'إذا شريحتك بتنشحن، اكبس «اشحن الشريحة» بصفحتها ومنشحنلك ياها على واتساب. غير هيك بتقدر تشتري باقة جديدة لنفس الوجهة من المتجر.'**
  String get faqRanOutA;

  /// No description provided for @faqMultiCountryQ.
  ///
  /// In ar, this message translates to:
  /// **'هل بقدر أستعمل الشريحة بأكثر من دولة؟'**
  String get faqMultiCountryQ;

  /// No description provided for @faqMultiCountryA.
  ///
  /// In ar, this message translates to:
  /// **'باقة الدولة بتشتغل بهديك الدولة بس. باقات المناطق والباقات العالمية بتشتغل بكل الدول المشمولة فيها.'**
  String get faqMultiCountryA;

  /// No description provided for @faqPaymentMethodsQ.
  ///
  /// In ar, this message translates to:
  /// **'شو طرق الدفع المتاحة؟'**
  String get faqPaymentMethodsQ;

  /// No description provided for @faqPaymentMethodsA.
  ///
  /// In ar, this message translates to:
  /// **'طرق الدفع المتاحة بتطلعلك بصفحة الدفع، ومنها تحويل CliQ من تطبيق بنكك.'**
  String get faqPaymentMethodsA;

  /// No description provided for @faqCliqQ.
  ///
  /// In ar, this message translates to:
  /// **'كيف بدفع بـ CliQ؟'**
  String get faqCliqQ;

  /// No description provided for @faqCliqA.
  ///
  /// In ar, this message translates to:
  /// **'اختار CliQ بصفحة الدفع، وبيطلعلك الاسم المستعار (Alias) والمبلغ. حوّل من تطبيق بنكك، وأول ما يوصلنا التحويل بنأكد طلبك وبتوصلك الشريحة على واتساب. في حد لعدد طلبات CliQ باليوم.'**
  String get faqCliqA;

  /// No description provided for @faqRefundQ.
  ///
  /// In ar, this message translates to:
  /// **'هل بقدر أسترجع المبلغ؟'**
  String get faqRefundQ;

  /// No description provided for @faqRefundA.
  ///
  /// In ar, this message translates to:
  /// **'شروط الاسترجاع موجودة بالشروط والأحكام. إذا عندك مشكلة بطلبك احكينا على واتساب وبنساعدك.'**
  String get faqRefundA;

  /// Title of the notifications inbox (11.7).
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get notificationsTitle;

  /// 11.7 top bar action: marks every entry read.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل كمقروء'**
  String get notificationsMarkAllRead;

  /// 11.7 tab with every entry.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get notificationsTabAll;

  /// 11.7 tab with the unread entries, before the count is known.
  ///
  /// In ar, this message translates to:
  /// **'غير مقروءة'**
  String get notificationsTabUnread;

  /// 11.7 Unread tab with the unread count, e.g. غير مقروءة (2). Western digits.
  ///
  /// In ar, this message translates to:
  /// **'غير مقروءة ({count})'**
  String notificationsTabUnreadCount(String count);

  /// 11.7 group heading: entries from today.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get notificationsGroupToday;

  /// 11.7 group heading: entries from yesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get notificationsGroupYesterday;

  /// 11.7 group heading: older entries.
  ///
  /// In ar, this message translates to:
  /// **'سابقاً'**
  String get notificationsGroupEarlier;

  /// Relative time of something that happened yesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get relativeYesterday;

  /// Relative time in days.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{قبل يوم} =2{قبل يومين} few{قبل {count} أيام} other{قبل {count} يوم}}'**
  String relativeDaysAgo(int count);

  /// 11.7 All tab with no entries.
  ///
  /// In ar, this message translates to:
  /// **'ما عندك إشعارات لسا'**
  String get notificationsEmptyTitle;

  /// 11.7 All tab with no entries: what will show here.
  ///
  /// In ar, this message translates to:
  /// **'رح نخبرك هون أول ما تجهز شريحتك أو يصير إشي على طلبك.'**
  String get notificationsEmptySubtitle;

  /// 11.7 Unread tab with nothing unread.
  ///
  /// In ar, this message translates to:
  /// **'ما في إشعارات جديدة'**
  String get notificationsUnreadEmptyTitle;

  /// 11.7 Unread tab with nothing unread.
  ///
  /// In ar, this message translates to:
  /// **'قرأت كل إشعاراتك.'**
  String get notificationsUnreadEmptySubtitle;

  /// Toast when pull to refresh fails on 11.7.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحدّث الإشعارات، جرّب كمان شوي'**
  String get notificationsRefreshFailed;

  /// End of the 11.7 list when the next page failed.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نجيب باقي الإشعارات'**
  String get notificationsLoadMoreFailed;

  /// Toast when mark all read fails.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحدّد الكل كمقروء، جرّب مرة ثانية'**
  String get notificationsMarkAllFailed;

  /// Screen-reader label of the bell on 01a and 11, with the unread count.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{الإشعارات} =1{الإشعارات، إشعار واحد مش مقروء} =2{الإشعارات، إشعارين مش مقروءين} few{الإشعارات، {count} إشعارات مش مقروءة} other{الإشعارات، {count} إشعار مش مقروء}}'**
  String notificationsBellLabel(int count);

  /// Screen-reader state of an unread entry on 11.7.
  ///
  /// In ar, this message translates to:
  /// **'مش مقروء'**
  String get notificationUnreadLabel;

  /// Checkout (04): CliQ is blocked by the daily limit and today's order is still open (API.md §6.1 open_order, §6.2).
  ///
  /// In ar, this message translates to:
  /// **'عندك طلب CliQ مفتوح اليوم'**
  String get checkoutOpenOrderTitle;

  /// Under checkoutOpenOrderTitle when the open order is awaiting payment.
  ///
  /// In ar, this message translates to:
  /// **'لسا ما حوّلت؟ افتح طلبك وبتلاقي تفاصيل التحويل.'**
  String get checkoutOpenOrderAwaiting;

  /// Under checkoutOpenOrderTitle when the open order is being processed.
  ///
  /// In ar, this message translates to:
  /// **'وصلنا تحويلك وعم نجهّز شريحتك. افتح طلبك وتابعه.'**
  String get checkoutOpenOrderProcessing;

  /// Button of the open CliQ order card on checkout (04).
  ///
  /// In ar, this message translates to:
  /// **'افتح الطلب'**
  String get checkoutOpenOrderAction;

  /// An awaiting-payment CliQ order came without its cliq block (04b, 11.1.1a): the error instead of an empty payment screen.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نعرض تفاصيل التحويل'**
  String get orderCliqMissingTitle;

  /// Under orderCliqMissingTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبك محفوظ، بس تفاصيل الدفع بـ CliQ ما وصلتنا. لا تحوّل هلأ، راسلنا على واتساب ومنبعتلك ياها.'**
  String get orderCliqMissingMessage;

  /// Prefilled WhatsApp message of the missing CliQ details error.
  ///
  /// In ar, this message translates to:
  /// **'مرحبا، طلبي رقم {orderNumber} مش ظاهرة فيه تفاصيل التحويل بـ CliQ.'**
  String orderCliqMissingSupportMessage(String orderNumber);

  /// Shown with a spinner while logout runs (11).
  ///
  /// In ar, this message translates to:
  /// **'عم نسجّل خروجك…'**
  String get profileLoggingOut;

  /// The router's error page for an unknown or broken link, shown for a moment before the Store opens.
  ///
  /// In ar, this message translates to:
  /// **'ما لقينا هالصفحة'**
  String get notFoundTitle;

  /// Under notFoundTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرابط غلط أو قديم. رح نرجّعك للمتجر.'**
  String get notFoundMessage;

  /// Toast when pull to refresh fails on a page without its own message; what was on screen stays.
  ///
  /// In ar, this message translates to:
  /// **'ما قدرنا نحدّث الصفحة، جرّب كمان شوي'**
  String get refreshFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
