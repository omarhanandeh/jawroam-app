// Debug-only gallery of every shared widget in each of its states, to compare
// with the Stitch design system (T-0.21). Reached at `/dev/gallery`, a route
// that only exists in debug builds (see `appRoutes`).
//
// Its own headings are developer text, not user-facing, so they aren't
// translated. Sample content is given in both languages.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/locale/locale_provider.dart';
import '../core/models/money.dart';
import '../core/models/order_status.dart';
import '../core/network/api_exception.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/widgets/app_bottom_sheet.dart';
import '../core/widgets/app_bottom_tab_bar.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/app_text_field.dart';
import '../core/widgets/app_toast.dart';
import '../core/widgets/app_top_bar.dart';
import '../core/widgets/duration_chips.dart';
import '../core/utils/bidi.dart';
import '../core/widgets/compat_banner.dart';
import '../core/widgets/confirm_dialog.dart';
import '../core/widgets/copy_row.dart';
import '../core/widgets/device_compat_row.dart';
import '../core/widgets/empty_state.dart';
import '../core/widgets/error_view.dart';
import '../core/widgets/flag_avatar.dart';
import '../core/widgets/glass_chip.dart';
import '../core/widgets/guest_login_prompt.dart';
import '../core/widgets/hero_strip.dart';
import '../core/widgets/info_chip.dart';
import '../core/widgets/install_card.dart';
import '../core/widgets/match_hint.dart';
import '../core/widgets/otp_input.dart';
import '../core/widgets/package_card.dart';
import '../core/widgets/password_field.dart';
import '../core/widgets/password_strength_meter.dart';
import '../core/widgets/phone_field.dart';
import '../core/widgets/price_text.dart';
import '../core/widgets/promo_carousel.dart';
import '../core/widgets/resend_timer.dart';
import '../core/widgets/result_screen.dart';
import '../core/widgets/rule_chip.dart';
import '../core/widgets/search_field.dart';
import '../core/widgets/selectable_option_card.dart';
import '../core/widgets/skeleton.dart';
import '../core/widgets/status_badge.dart';
import '../core/widgets/sticky_cta_bar.dart';
import '../core/widgets/underline_tabs.dart';
import '../core/widgets/whatsapp_fab.dart';
import '../core/widgets/whatsapp_support_card.dart';
import '../features/checkout/domain/order.dart' show EsimInstall;
import '../features/packages/domain/package.dart';
import '../features/packages/domain/package_offers.dart';
import '../features/store/domain/destination.dart';
import '../features/store/presentation/widgets/destination_tile.dart';
import '../l10n/app_localizations.dart';
import '../core/widgets/menu_list.dart';
import '../core/widgets/menu_tile.dart';

/// Picks the Arabic or English sample text for the current locale.
String _s(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

/// Every shared widget, grouped by task, with an ar/en switch in the top bar.
/// The switch changes the app's language, so sheets, dialogs and pushed
/// screens follow it too.
class WidgetGalleryPage extends ConsumerWidget {
  const WidgetGalleryPage({super.key});

  static const List<(String, WidgetBuilder)> sections = [
    ('Buttons', _buttons),
    ('Price, CTA bar, toast', _priceCtaToast),
    ('Top bar, tab bar', _bars),
    ('Fields', _fields),
    ('Option cards, sheets, dialogs', _optionsSheetsDialogs),
    ('Empty, error, loading', _feedback),
    ('Result screen, guest prompt', _resultAndGuest),
    ('Status badge, WhatsApp', _statusWhatsApp),
    ('Flags, destination rows', _flagsAndRows),
    ('Tabs, promo carousel', _tabsAndCarousel),
    ('Compat banner', _compatBanners),
    ('Hero strip, chips', _heroAndChips),
    ('Package cards, duration chips', _packageCards),
    ('Phone and password fields', _phoneAndPassword),
    ('OTP input, resend timer', _otpAndResend),
    ('Copy rows, device compat rows', _copyAndCompatRows),
    ('Install card', _installCards),
    ('Menu list', _menu),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isArabic = locale.languageCode == 'ar';
    return Scaffold(
      appBar: AppTopBar(
        title: 'Widget gallery',
        actions: [
          TextButton(
            key: const ValueKey('galleryLocaleSwitch'),
            onPressed: () => ref
                .read(localeProvider.notifier)
                .setLocale(Locale(isArabic ? 'en' : 'ar')),
            child: Text(isArabic ? 'EN' : 'ع'),
          ),
        ],
      ),
      floatingActionButton: const WhatsAppFab(message: 'Gallery'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final (title, builder) in sections) ...[
            _SectionHeader(title),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: Builder(builder: builder),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.sm,
      ),
      color: colors.surfaceContainer,
      child: Text(
        title,
        textDirection: TextDirection.ltr,
        style: AppTextStyles.labelLg.copyWith(color: colors.textMuted),
      ),
    );
  }
}

/// A small caption above a sample.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Text(
      text,
      textDirection: TextDirection.ltr,
      style: AppTextStyles.labelSm.copyWith(
        color: AppColors.of(context).textMuted,
      ),
    ),
  );
}

Widget _column(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

Widget _wrap(List<Widget> children) => Wrap(
  spacing: AppSpacing.sm,
  runSpacing: AppSpacing.sm,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: children,
);

// T-0.15 ---------------------------------------------------------------------

Widget _buttons(BuildContext context) {
  final label = _s(context, 'متابعة', 'Continue');
  void tap() {}
  return _column([
    const _Label('Variants'),
    _wrap([
      AppButton.primary(label: label, onPressed: tap),
      AppButton.secondary(label: label, onPressed: tap),
      AppButton.text(label: label, onPressed: tap),
      AppButton.danger(
        label: _s(context, 'تسجيل الخروج', 'Log out'),
        onPressed: tap,
      ),
      AppButton.whatsapp(label: 'WhatsApp', onPressed: tap),
      AppButton.accentOutline(
        label: _s(context, 'تعديل الحساب', 'Edit account'),
        leadingIcon: Symbols.edit,
        onPressed: tap,
      ),
    ]),
    const _Label('Icons (trailing arrow mirrors in RTL)'),
    _wrap([
      AppButton.primary(
        label: label,
        trailingIcon: Symbols.arrow_forward,
        mirrorIconsInRtl: true,
        onPressed: tap,
      ),
      AppButton.secondary(
        label: label,
        leadingIcon: Symbols.bolt,
        onPressed: tap,
      ),
    ]),
    const _Label('Loading, disabled'),
    _wrap([
      AppButton.primary(label: label, loading: true, onPressed: tap),
      AppButton.primary(label: label, onPressed: null),
      AppButton.secondary(label: label, onPressed: null),
    ]),
    const _Label('Expanded'),
    AppButton.primary(label: label, expand: true, onPressed: tap),
  ]);
}

Widget _priceCtaToast(BuildContext context) {
  const price = Money(6.5, 'JOD');
  return _column([
    const _Label('PriceText: normal, negative, strikethrough'),
    _wrap([
      PriceText(price, style: AppTextStyles.headlineMd),
      const PriceText(Money(1.3, 'JOD'), negative: true),
      const PriceText(Money(8, 'JOD'), strikethrough: true),
    ]),
    const _Label('StickyCtaBar: with total and footnote; CTA only'),
    StickyCtaBar(
      total: price,
      cta: AppButton.primary(
        label: _s(context, 'ادفع الآن', 'Pay now'),
        onPressed: () {},
      ),
      footnote: Text(_s(context, 'شامل الضريبة', 'Tax included')),
    ),
    const SizedBox(height: AppSpacing.sm),
    StickyCtaBar(
      cta: AppButton.primary(
        label: _s(context, 'حفظ التغييرات', 'Save changes'),
        expand: true,
        onPressed: () {},
      ),
    ),
    const _Label('AppToast'),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton.secondary(
        label: 'Show toast',
        onPressed: () => AppToast.show(
          context,
          _s(context, 'تم نسخ رقم المرجع', 'Reference copied'),
          icon: Symbols.check_circle,
        ),
      ),
    ),
  ]);
}

// T-0.16 ---------------------------------------------------------------------

Widget _bars(BuildContext context) => _column([
  const _Label('AppTopBar: back + title + subtitle'),
  AppTopBar(
    title: _s(context, 'تفاصيل الطلب', 'Order details'),
    subtitle: '#JW-20261211-0042',
    showBack: true,
    onBack: () {},
  ),
  const _Label('AppTopBar: actions'),
  AppTopBar(
    title: _s(context, 'المساعدة', 'Help'),
    showBack: true,
    onBack: () {},
    actions: [TextButton(onPressed: () {}, child: const Text('EN'))],
  ),
  const _Label('AppTopBar: frosted, no back'),
  AppTopBar(
    title: _s(context, 'تسجيل الدخول', 'Log in'),
    showBack: false,
    frosted: true,
  ),
  const _Label('AppTopBar.tabRoot (64px)'),
  AppTopBar.tabRoot(title: _s(context, 'حسابي', 'Account')),
  const _Label('AppBottomTabBar (tap to switch)'),
  const _TabBarSample(),
]);

class _TabBarSample extends StatefulWidget {
  const _TabBarSample();

  @override
  State<_TabBarSample> createState() => _TabBarSampleState();
}

class _TabBarSampleState extends State<_TabBarSample> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => MediaQuery.removePadding(
    context: context,
    removeBottom: true,
    child: AppBottomTabBar(
      currentIndex: _index,
      onTap: (i) => setState(() => _index = i),
      items: [
        AppTabItem(
          icon: Symbols.travel_explore,
          label: _s(context, 'المتجر', 'Store'),
        ),
        AppTabItem(
          icon: Symbols.sim_card,
          label: _s(context, 'شرائحي', 'My eSIMs'),
        ),
        AppTabItem(
          icon: Symbols.person,
          label: _s(context, 'حسابي', 'Account'),
        ),
      ],
    ),
  );
}

// T-0.17 ---------------------------------------------------------------------

Widget _fields(BuildContext context) => _column([
  const _Label('Bordered: label, hint, helper'),
  AppTextField(
    label: _s(context, 'الاسم', 'Name'),
    hint: _s(context, 'اسمك الكامل', 'Your full name'),
    helperText: _s(context, 'مثل ما هو بالهوية', 'As on your ID'),
  ),
  const _Label('Filled, leading icon, LTR'),
  AppTextField(
    variant: AppTextFieldVariant.filled,
    label: _s(context, 'البريد الإلكتروني', 'Email'),
    hint: 'name@example.com',
    leadingIcon: Symbols.mail,
    ltr: true,
  ),
  const _Label('Password (obscure toggle)'),
  AppTextField(label: _s(context, 'كلمة السر', 'Password'), obscure: true),
  const _Label('Error from the API (422)'),
  AppTextField(
    label: _s(context, 'البريد الإلكتروني', 'Email'),
    ltr: true,
    apiField: 'email',
    apiError: ApiException(
      errorCode: ApiErrorCode.validationFailed,
      statusCode: 422,
      errors: {
        'email': [
          _s(context, 'البريد مستخدم من قبل', 'Email is already taken'),
        ],
      },
    ),
  ),
  const _Label('Disabled'),
  AppTextField(
    label: _s(context, 'الهاتف', 'Phone'),
    hint: '7X XXX XXXX',
    enabled: false,
  ),
  const _Label('SearchField'),
  SearchField(
    hint: _s(context, 'ابحث عن وجهة...', 'Search destinations…'),
    onChanged: (_) {},
  ),
]);

// T-0.18 ---------------------------------------------------------------------

Widget _optionsSheetsDialogs(BuildContext context) => _column([
  const _Label('SelectableOptionCard: radio (tap to select)'),
  const _OptionCardsSample(),
  const _Label('Disabled'),
  SelectableOptionCard(
    title: 'CliQ',
    subtitle: _s(context, 'متاح داخل الأردن فقط', 'Only available in Jordan'),
    leading: const Icon(Symbols.account_balance),
    selected: false,
    enabled: false,
    onTap: () {},
  ),
  const _Label('Check indicator (11.3)'),
  SelectableOptionCard(
    title: 'العربية',
    indicator: OptionIndicator.check,
    selected: true,
    onTap: () {},
  ),
  const SizedBox(height: AppSpacing.sm),
  SelectableOptionCard(
    title: 'English',
    titleDirection: TextDirection.ltr,
    indicator: OptionIndicator.check,
    selected: false,
    onTap: () {},
  ),
  const _Label('Sheet and dialogs'),
  _wrap([
    AppButton.secondary(
      label: 'Sheet',
      onPressed: () => showAppSheet<void>(
        context: context,
        title: _s(context, 'وين نبعتلك الرمز؟', 'Where should we send it?'),
        child: const _OptionCardsSample(),
      ),
    ),
    AppButton.secondary(
      label: 'Dialog',
      onPressed: () => showConfirmDialog(
        context: context,
        title: _s(context, 'إلغاء الطلب؟', 'Cancel the order?'),
        message: _s(context, 'ما رح تقدر ترجع عنه.', 'This can’t be undone.'),
        confirmLabel: _s(context, 'نعم', 'Yes'),
        icon: Symbols.help,
      ),
    ),
    AppButton.secondary(
      label: 'Destructive dialog',
      onPressed: () => showConfirmDialog(
        context: context,
        title: _s(context, 'تسجيل الخروج؟', 'Log out?'),
        confirmLabel: _s(context, 'تسجيل الخروج', 'Log out'),
        icon: Symbols.logout,
        destructive: true,
      ),
    ),
  ]),
]);

class _OptionCardsSample extends StatefulWidget {
  const _OptionCardsSample();

  @override
  State<_OptionCardsSample> createState() => _OptionCardsSampleState();
}

class _OptionCardsSampleState extends State<_OptionCardsSample> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => _column([
    SelectableOptionCard(
      title: _s(context, 'واتساب', 'WhatsApp'),
      badge: _s(context, 'مُستحسن', 'Recommended'),
      subtitle: _s(
        context,
        'بيوصلك حتى لو كنت برا الأردن',
        'Reaches you even outside Jordan',
      ),
      leading: const Icon(Symbols.chat),
      selected: _selected == 0,
      onTap: () => setState(() => _selected = 0),
    ),
    const SizedBox(height: AppSpacing.sm),
    SelectableOptionCard(
      title: 'CliQ',
      leading: const Icon(Symbols.account_balance),
      selected: _selected == 1,
      onTap: () => setState(() => _selected = 1),
      body: Text(_s(context, 'الاسم المستعار: JAWROAM', 'Alias: JAWROAM')),
    ),
  ]);
}

// T-0.19 ---------------------------------------------------------------------

Widget _feedback(BuildContext context) => _column([
  const _Label('EmptyState (11.1a)'),
  EmptyState(
    icon: Symbols.receipt_long,
    title: _s(context, 'ما عندك طلبات لسا', 'No orders yet'),
    subtitle: _s(
      context,
      'أول ما تشتري شريحة، بيطلع طلبك هون',
      'Your orders show up here once you buy an eSIM',
    ),
    action: AppButton.primary(
      label: _s(context, 'تصفّح الباقات', 'Browse plans'),
      trailingIcon: Symbols.arrow_forward,
      mirrorIconsInRtl: true,
      onPressed: () {},
    ),
  ),
  const _Label('EmptyState.compact (01.1)'),
  EmptyState.compact(
    icon: Symbols.travel_explore,
    title: _s(context, 'ما لقينا نتيجة', 'No results'),
    subtitle: _s(context, 'جرّب تبحث بتاب ثاني', 'Try another tab'),
    links: [
      TextButton(
        onPressed: () {},
        child: Text(_s(context, 'مناطق', 'Regions')),
      ),
    ],
  ),
  const _Label('ErrorView: offline'),
  ErrorView(
    error: const ApiException(errorCode: ApiErrorCode.networkError),
    onRetry: () {},
  ),
  const _Label('ErrorView: server message'),
  ErrorView(
    error: ApiException(
      errorCode: ApiErrorCode.maintenance,
      statusCode: 503,
      message: _s(context, 'الخدمة تحت الصيانة', 'Under maintenance'),
    ),
    onRetry: () {},
  ),
  const _Label('ErrorView: generic, no retry'),
  const ErrorView(error: ApiException.serverError()),
  const _Label('SkeletonRow, SkeletonCard'),
  const SkeletonRow(),
  const SizedBox(height: AppSpacing.sm),
  const SkeletonCard(),
]);

Widget _resultAndGuest(BuildContext context) {
  void push(ResultTone tone, String title, String subtitle) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ResultScreen(
            tone: tone,
            title: title,
            subtitle: subtitle,
            onClose: () => Navigator.of(context).pop(),
            badge: const Text('+962 7 9123 4567'),
            footer: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_s(context, 'رجوع للمتجر', 'Back to store')),
            ),
          ),
        ),
      );
  return _column([
    const _Label('ResultScreen (opens full screen)'),
    _wrap([
      AppButton.secondary(
        label: 'Pending',
        onPressed: () => push(
          ResultTone.pending,
          _s(context, 'استلمنا طلبك', 'We received your order'),
          _s(
            context,
            'رح نأكد طلبك أول ما يوصلنا التحويل',
            'We’ll confirm your order as soon as we receive the transfer.',
          ),
        ),
      ),
      AppButton.secondary(
        label: 'Success',
        onPressed: () => push(
          ResultTone.success,
          _s(context, 'تم الشراء بنجاح', 'Purchase complete'),
          _s(
            context,
            'بعتنالك الشريحة وخطوات التثبيت على واتساب',
            'We sent your eSIM and install steps on WhatsApp',
          ),
        ),
      ),
      AppButton.secondary(
        label: 'Failure',
        onPressed: () => push(
          ResultTone.failure,
          _s(context, 'ما تم الدفع', 'Payment failed'),
          _s(context, 'جرّب مرة ثانية', 'Please try again'),
        ),
      ),
    ]),
    const _Label('GuestLoginPrompt (opens login with from=/dev/gallery)'),
    const GuestLoginPrompt(),
  ]);
}

// T-0.20 ---------------------------------------------------------------------

Widget _statusWhatsApp(BuildContext context) => _column([
  const _Label('StatusBadge: every API status'),
  _wrap([for (final s in OrderStatus.values) StatusBadge(status: s)]),
  const _Label('Label override (06)'),
  Align(
    alignment: AlignmentDirectional.centerStart,
    child: StatusBadge(
      status: OrderStatus.awaitingPayment,
      label: _s(context, 'بانتظار التأكيد', 'Awaiting confirmation'),
    ),
  ),
  const _Label(
    'WhatsApp widgets (hidden when app-config has no support.whatsapp_url; '
    'the FAB is at the bottom of this page)',
  ),
  const WhatsAppSupportCard(message: 'Gallery'),
  const SizedBox(height: AppSpacing.md),
  WhatsAppSupportCard.compact(
    title: _s(context, 'عندك مشكلة بهالطلب؟', 'Problem with this order?'),
    subtitle: _s(
      context,
      'رح نبعت رقم الطلب مع رسالتك',
      'We’ll send the order number with your message',
    ),
    message: 'JW-20261211-0042',
  ),
]);

// T-1.4 ----------------------------------------------------------------------

Destination _destination(
  BuildContext context, {
  required int id,
  required DestinationType type,
  required String code,
  required String ar,
  required String en,
  String? flag,
  int? countries,
  required num from,
  bool popular = false,
}) => Destination(
  id: id,
  type: type,
  code: code,
  slug: en.toLowerCase(),
  name: _s(context, ar, en),
  flagUrl: flag,
  imageUrl: null,
  countriesCount: countries,
  fromPrice: Money(from, 'JOD'),
  isPopular: popular,
);

Widget _flagsAndRows(BuildContext context) => _column([
  const _Label('FlagAvatar: 24, 28, 32, 36 (image, emoji fallback, icons)'),
  _wrap([
    for (final size in const [
      FlagSize.xs,
      FlagSize.sm,
      FlagSize.md,
      FlagSize.lg,
    ])
      FlagAvatar(
        url: 'https://jawroam.com/storage/flags/tr.svg',
        code: 'TR',
        size: size,
      ),
    const FlagAvatar(code: 'JO'),
    const FlagAvatar(icon: FlagAvatar.regionIcon),
    const FlagAvatar(icon: FlagAvatar.globalIcon),
  ]),
  const _Label('FlagStack (03): five flags and "+29"'),
  const Align(
    alignment: AlignmentDirectional.centerStart,
    child: FlagStack(
      flags: [
        (url: null, code: 'DE'),
        (url: null, code: 'FR'),
        (url: null, code: 'IT'),
        (url: null, code: 'ES'),
        (url: null, code: 'GB'),
      ],
      total: 34,
    ),
  ),
  const _Label('DestinationRow: country, popular badge, region, global'),
  DestinationTile(
    destination: _destination(
      context,
      id: 7,
      type: DestinationType.country,
      code: 'TR',
      ar: 'تركيا',
      en: 'Turkey',
      flag: 'https://jawroam.com/storage/flags/tr.svg',
      from: 2.5,
    ),
    onTap: () {},
  ),
  const SizedBox(height: AppSpacing.sm),
  DestinationTile(
    destination: _destination(
      context,
      id: 12,
      type: DestinationType.country,
      code: 'AE',
      ar: 'الإمارات العربية المتحدة',
      en: 'United Arab Emirates',
      from: 3.5,
      popular: true,
    ),
    showPopularBadge: true,
    onTap: () {},
  ),
  const SizedBox(height: AppSpacing.sm),
  DestinationTile(
    destination: _destination(
      context,
      id: 40,
      type: DestinationType.region,
      code: 'EU-42',
      ar: 'أوروبا',
      en: 'Europe',
      countries: 42,
      from: 6,
    ),
    onTap: () {},
  ),
  const SizedBox(height: AppSpacing.sm),
  DestinationTile(
    destination: _destination(
      context,
      id: 90,
      type: DestinationType.global,
      code: 'GL-120',
      ar: 'عالمي',
      en: 'Global',
      countries: 120,
      from: 15,
    ),
    onTap: () {},
  ),
]);

// T-1.5 ----------------------------------------------------------------------

Widget _tabsAndCarousel(BuildContext context) {
  void tap(String title) => AppToast.show(context, title);
  PromoSlide slide(String name, String ar, String en) {
    final title = _s(context, ar, en);
    return PromoSlide(
      imageUrl: 'https://jawroam.com/storage/banners/$name.jpg',
      title: title,
      onTap: () => tap(title),
    );
  }

  return _column([
    const _Label('PromoCarousel: 3 slides (titles show until images load)'),
    PromoCarousel(
      slides: [
        slide('welcome', 'خصم 20% على أول شريحة', '20% off your first eSIM'),
        slide('europe', 'باقة أوروبا الموحّدة', 'One plan for all of Europe'),
        slide('gulf', 'مسافر للخليج؟', 'Travelling to the Gulf?'),
      ],
    ),
    const _Label('PromoCarousel: one slide (no dots, no auto-advance)'),
    PromoCarousel(
      slides: [slide('turkey', 'تركيا بأسعار مميزة', 'Turkey for less')],
    ),
    const _Label('UnderlineTabs: 3 tabs'),
    _TabsSample(
      labels: [
        _s(context, 'دول', 'Countries'),
        _s(context, 'مناطق', 'Regions'),
        _s(context, 'عالمية', 'Global'),
      ],
    ),
    const _Label('UnderlineTabs: 2 tabs'),
    _TabsSample(
      labels: [
        _s(context, 'باقات البيانات', 'Data plans'),
        _s(context, 'غير محدودة', 'Unlimited'),
      ],
    ),
  ]);
}

class _TabsSample extends StatefulWidget {
  const _TabsSample({required this.labels});

  final List<String> labels;

  @override
  State<_TabsSample> createState() => _TabsSampleState();
}

class _TabsSampleState extends State<_TabsSample> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => UnderlineTabs(
    labels: widget.labels,
    selected: _selected,
    onChanged: (i) => setState(() => _selected = i),
  );
}

// T-1.6 ----------------------------------------------------------------------

Widget _compatBanners(BuildContext context) {
  void check() => AppToast.show(context, '/device-check');
  return _column([
    const _Label('Supported (no device name, chevron only)'),
    CompatBanner(variant: CompatBannerVariant.supported, onCheck: check),
    const _Label('Varies: the device name and a neutral "Check"'),
    CompatBanner(
      variant: CompatBannerVariant.varies,
      deviceName: 'Galaxy S20',
      onCheck: check,
    ),
    const _Label('Unknown (before the check, or no match)'),
    CompatBanner(variant: CompatBannerVariant.unknown, onCheck: check),
    const _Label('Unsupported'),
    CompatBanner(variant: CompatBannerVariant.unsupported, onCheck: check),
    const _Label('Unknown, no onCheck: no "Check"'),
    const CompatBanner(variant: CompatBannerVariant.unknown),
  ]);
}

// T-1.9 ----------------------------------------------------------------------

Widget _heroAndChips(BuildContext context) {
  final t = AppLocalizations.of(context)!;
  final instant = GlassChip(
    label: t.heroChipStartsOnFirstUse,
    dot: AppColors.of(context).success,
  );
  const speed = GlassChip(label: '4G/5G', ltr: true);
  return _column([
    const _Label('Country (02): photo, flag, operators'),
    HeroStrip(
      name: _s(context, 'تركيا', 'Turkey'),
      nameAlt: _s(context, 'Turkey', 'تركيا'),
      imageUrl: 'https://jawroam.com/storage/countries/turkey.jpg',
      flagUrl: 'https://jawroam.com/storage/flags/tr.svg',
      flagCode: 'TR',
      operators: const ['Turkcell', 'Vodafone', 'Türk Telekom'],
      chips: [instant, speed],
    ),
    const _Label('Region (03): icon and country count, no photo'),
    HeroStrip(
      name: _s(context, 'أوروبا', 'Europe'),
      nameAlt: _s(context, 'Europe', 'أوروبا'),
      icon: FlagAvatar.regionIcon,
      countriesCount: 34,
      chips: [instant, speed],
    ),
    const _Label('Info chips (11.1.x)'),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        const InfoChip(label: '5 GB', ltr: true),
        InfoChip(label: _s(context, '15 يوم', '15 days')),
      ],
    ),
  ]);
}

// T-1.10 ---------------------------------------------------------------------

Package _galleryPackage(
  int days,
  num price, {
  num? gb,
  DailyCap? cap,
  num? original,
  bool bestValue = false,
}) => Package(
  offerId: '$days:$gb:$price',
  packageId: days,
  type: gb == null ? PackageType.unlimited : PackageType.data,
  name: 'Sample',
  days: days,
  dataGb: gb,
  dataMb: gb == null ? null : (gb * 1024).round(),
  dailyCap: cap,
  price: Money(price, 'JOD'),
  originalPrice: original == null ? null : Money(original, 'JOD'),
  bestValue: bestValue,
  popular: false,
  speed: '4G/5G',
  operators: const [],
  topupSupported: false,
  validityStarts: null,
  coveredCountriesCount: 1,
);

final _galleryOffers = PackageOffers([
  _galleryPackage(7, 2.5, gb: 0.49),
  _galleryPackage(7, 4.5, gb: 3),
  _galleryPackage(15, 6.5, gb: 5),
  _galleryPackage(30, 9.5, gb: 10, original: 12, bestValue: true),
  _galleryPackage(
    7,
    21,
    cap: const DailyCap(
      dataGb: 1,
      dataMb: 1024,
      afterCap: '512 Kbps',
      perDay: true,
    ),
  ),
  _galleryPackage(
    10,
    16.5,
    cap: const DailyCap(
      dataGb: 1,
      dataMb: 1024,
      afterCap: '384 Kbps',
      perDay: false,
    ),
  ),
]);

Widget _packageCards(BuildContext context) => const _PackageCardsSample();

/// Tabs are left to T-1.11: the sample filters both lists with one row of
/// chips per type.
class _PackageCardsSample extends StatefulWidget {
  const _PackageCardsSample();

  @override
  State<_PackageCardsSample> createState() => _PackageCardsSampleState();
}

class _PackageCardsSampleState extends State<_PackageCardsSample> {
  int? _days;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final type in _galleryOffers.tabs) {
      children.add(_Label(type.wire));
      children.add(
        DurationChips(
          chips: _galleryOffers.chips(type),
          total: _galleryOffers.ofType(type).length,
          selected: _days,
          onChanged: (days) => setState(() => _days = days),
        ),
      );
      for (final p in _galleryOffers.filter(type, value: _days)) {
        children.add(
          PackageCard(
            package: p,
            selected: _selected == p.offerId,
            onTap: () => setState(() => _selected = p.offerId),
          ),
        );
      }
    }
    return _column(children);
  }
}

// T-2.4 ----------------------------------------------------------------------

Widget _phoneAndPassword(BuildContext context) => _column([
  const _Label('PhoneField: bordered (type 07…, or paste +962…)'),
  PhoneField(label: _s(context, 'رقم الهاتف', 'Phone number')),
  const _Label('PhoneField: filled'),
  PhoneField(
    label: _s(context, 'رقم الهاتف', 'Phone number'),
    variant: AppTextFieldVariant.filled,
  ),
  const _Label('PhoneField: read-only, verified'),
  PhoneField(
    label: _s(context, 'رقم الهاتف', 'Phone number'),
    value: '+962791234567',
    readOnly: true,
    verified: true,
  ),
  const _Label('PasswordField + meter + match hint + rules (type to try)'),
  const _PasswordSample(),
  const _Label('RuleChip: met / not met'),
  _wrap([
    RuleChip(label: _s(context, 'قاعدة متحققة', 'Rule met'), met: true),
    RuleChip(label: _s(context, 'قاعدة ناقصة', 'Rule not met'), met: false),
  ]),
]);

class _PasswordSample extends StatefulWidget {
  const _PasswordSample();

  @override
  State<_PasswordSample> createState() => _PasswordSampleState();
}

class _PasswordSampleState extends State<_PasswordSample> {
  String _password = '';
  String _confirmation = '';

  @override
  Widget build(BuildContext context) => _column([
    PasswordField(
      label: _s(context, 'كلمة السر الجديدة', 'New password'),
      newPassword: true,
      onChanged: (v) => setState(() => _password = v),
    ),
    const SizedBox(height: 12),
    PasswordStrengthMeter(password: _password),
    const SizedBox(height: AppSpacing.lg),
    PasswordField(
      label: _s(context, 'تأكيد كلمة السر', 'Confirm password'),
      hint: _s(context, 'أعد كتابة كلمة السر', 'Type the password again'),
      newPassword: true,
      onChanged: (v) => setState(() => _confirmation = v),
    ),
    MatchHint(password: _password, confirmation: _confirmation),
    const SizedBox(height: AppSpacing.lg),
    PasswordRulesBox(password: _password),
  ]);
}

// T-2.7 ----------------------------------------------------------------------

Widget _otpAndResend(BuildContext context) => _column([
  const _Label('OtpInput (type, paste "code: 482913", backspace)'),
  const OtpInput(),
  const _Label('OtpInput: error'),
  OtpInput(
    controller: TextEditingController(text: '48291'),
    errorText: _s(
      context,
      'الرمز غلط، جرّب مرة ثانية',
      'Wrong code, try again',
    ),
  ),
  const _Label('OtpInput: disabled'),
  OtpInput(controller: TextEditingController(text: '482913'), enabled: false),
  const _Label('ResendTimer: 10 s, then resend + SMS'),
  const _ResendSample(),
  const _Label('ResendTimer: ended, SMS already used'),
  ResendTimer(seconds: 0, onResend: () {}),
]);

class _ResendSample extends StatefulWidget {
  const _ResendSample();

  @override
  State<_ResendSample> createState() => _ResendSampleState();
}

class _ResendSampleState extends State<_ResendSample> {
  DateTime _sentAt = DateTime.now();

  void _send() => setState(() => _sentAt = DateTime.now());

  @override
  Widget build(BuildContext context) => ResendTimer(
    seconds: 10,
    sentAt: _sentAt,
    onResend: _send,
    onSendSms: _send,
  );
}

// T-3.4 ----------------------------------------------------------------------

Widget _copyAndCompatRows(BuildContext context) {
  void check() => AppToast.show(context, '/device-check');
  return _column([
    const _Label('Copy row, boxed (04b): tap to copy'),
    CopyRow(
      label: _s(context, 'اسم المستخدم (CliQ Alias)', 'CliQ alias'),
      value: 'JAWROAM',
    ),
    const SizedBox(height: AppSpacing.sm),
    CopyRow(
      label: _s(context, 'المبلغ', 'Amount'),
      value: '${ltrIsolate('8.55')} ${_s(context, 'د.أ', 'JOD')}',
      copyValue: '8.55',
      ltr: false,
      helper: _s(context, 'حوّل المبلغ بالزبط', 'Send the exact amount'),
    ),
    const SizedBox(height: AppSpacing.sm),
    CopyRow(
      label: _s(context, 'رقم المرجع', 'Reference'),
      value: '482913',
      helper: _s(
        context,
        'اكتبه بخانة الملاحظات أو الغرض بتطبيق البنك',
        'Write it in the note in your bank app',
      ),
      helperIsWarning: true,
    ),
    const _Label('Copy row, inline (11.1.1a payment card)'),
    CopyRow.inline(
      label: _s(context, 'رقم المرجع', 'Reference'),
      value: '482913',
    ),
    const _Label('Device row: supported (04)'),
    const DeviceCompatRow(
      variant: CompatBannerVariant.supported,
      deviceName: 'iPhone 15 Pro',
    ),
    const _Label('Device row: unsupported (04a)'),
    const DeviceCompatRow(variant: CompatBannerVariant.unsupported),
    const _Label('Device row: unknown (what the MVP shows)'),
    DeviceCompatRow(variant: CompatBannerVariant.unknown, onCheck: check),
  ]);
}

// T-3.8 ----------------------------------------------------------------------

EsimInstall _galleryInstall({bool available = true}) => EsimInstall.fromJson({
  'available': available,
  'lpa': available ? r'LPA:1$smdp.example.com$1203-ABCD-1234' : null,
  'ios_install_url':
      'https://esimsetup.apple.com/esim_qrcode_provisioning?carddata=x',
  'android_install_url':
      'https://esimsetup.android.com/esim_qrcode_provisioning?carddata=x',
  'qr_image_url': null,
  'share_url': 'https://jawroam.com/i/mk1203Xk3',
});

Widget _installCards(BuildContext context) {
  void steps() => AppToast.show(context, '/install-steps');
  return _column([
    const _Label('Compact (06a): QR behind "Show QR"'),
    InstallCard(install: _galleryInstall(), look: InstallCardLook.compact),
    const _Label('Not installed (11.1.1b)'),
    InstallCard(
      install: _galleryInstall(),
      whatsappPhone: '+962791234567',
      onInstallSteps: steps,
    ),
    const _Label('Installed (11.1.1c)'),
    InstallCard(
      install: _galleryInstall(),
      look: InstallCardLook.installed,
      whatsappPhone: '+962791234567',
      onInstallSteps: steps,
    ),
    const _Label('Being prepared (install.available = false)'),
    InstallCard(
      install: _galleryInstall(available: false),
      onInstallSteps: steps,
    ),
  ]);
}

Widget _menu(BuildContext context) => _column([
  const _Label('MenuList / MenuTile (11): value, badge, plain'),
  MenuList(
    children: [
      MenuTile(
        icon: Symbols.receipt_long,
        label: _s(context, 'طلباتي', 'My orders'),
        badgeCount: 2,
        onTap: () {},
      ),
      MenuTile(
        icon: Symbols.language,
        label: _s(context, 'اللغة', 'Language'),
        value: _s(context, 'العربية', 'English'),
        onTap: () {},
      ),
      MenuTile(
        icon: Symbols.support_agent,
        label: _s(context, 'المساعدة', 'Help'),
        onTap: () {},
      ),
    ],
  ),
]);
