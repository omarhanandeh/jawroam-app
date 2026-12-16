import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/placeholder_pages.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/device_compat_row.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/core/widgets/sticky_cta_bar.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_errors.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/checkout_sections.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/promo_code_row.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// Wraps the mock repository: can hold "Pay now" and fail the next load.
class _Checkout implements CheckoutRepository {
  _Checkout(this.inner);

  final CheckoutRepository inner;
  ApiException? failLoad;

  /// Answers like a server that doesn't send `destination` yet.
  bool dropDestination = false;
  ApiException? failOrder;
  Completer<void>? holdOrder;

  /// Holds the next options request until completed.
  Completer<void>? holdOptions;
  int loads = 0;
  int orders = 0;

  /// The `coupon_code` of every options request and order, in order.
  final optionCodes = <String?>[];
  final orderCodes = <String?>[];

  @override
  Future<CheckoutOptions> options(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    loads++;
    optionCodes.add(couponCode);
    final hold = holdOptions;
    if (hold != null) {
      holdOptions = null;
      await hold.future;
    }
    final error = failLoad;
    if (error != null) {
      failLoad = null;
      throw error;
    }
    final options = await inner.options(
      packageId,
      days,
      couponCode: couponCode,
    );
    if (!dropDestination) return options;
    return CheckoutOptions(
      package: options.package,
      methods: options.methods,
      couponCode: options.couponCode,
      contactPhone: options.contactPhone,
    );
  }

  @override
  Future<Order> createOrder(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    orders++;
    orderCodes.add(couponCode);
    await holdOrder?.future;
    final error = failOrder;
    if (error != null) throw error;
    return inner.createOrder(packageId, days, couponCode: couponCode);
  }
}

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, _Checkout)> open(
    WidgetTester tester,
    String location, {
    CompatState compat = const CompatState(status: CompatStatus.supported),
    void Function(_Checkout)? setup,
  }) async {
    final store = MemorySessionStore()
      ..write(StoredSession(token: '7|abc', user: user));
    late _Checkout checkout;
    // A phone screen, so the whole page is built.
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await pumpTestApp(
      tester,
      store: store,
      overrides: [
        compatStateProvider.overrideWithValue(compat),
        checkoutRepositoryProvider.overrideWith((ref) {
          final inner = MockCheckoutRepository(
            ref.watch(mockFixturesProvider),
            ref.watch(mockOrderBookProvider),
            signedInPhone: () => ref.read(sessionProvider).user?.phone,
          );
          checkout = _Checkout(inner);
          setup?.call(checkout);
          return checkout;
        }),
      ],
    );
    await app.go('/store');
    unawaited(app.router.push(location));
    await tester.pumpAndSettle();
    return (app, checkout);
  }

  AppButton cta(WidgetTester tester) =>
      tester.widget<AppButton>(find.byType(AppButton).last);

  SelectableOptionCard cliq(WidgetTester tester) =>
      tester.widget<SelectableOptionCard>(find.byType(SelectableOptionCard));

  testWidgets('shows the summary, number, CliQ and the price lines', (
    tester,
  ) async {
    await open(tester, '/checkout?package_id=303&days=30&slug=turkey');
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(find.text('الدفع'), findsOneWidget);
    expect(find.text('تركيا'), findsOneWidget);
    expect(find.textContaining('30'), findsWidgets);
    expect(find.byType(DeviceCompatRow), findsOneWidget);
    expect(find.text('79 123 4567'), findsOneWidget);
    expect(cliq(tester).selected, isTrue);
    expect(cliq(tester).enabled, isTrue);
    expect(cliq(tester).badge, isNotNull);
    expect(find.text('سعر الباقة'), findsOneWidget);
    expect(find.text('خصم الباقة'), findsOneWidget);
    expect(find.text('خصم الكود'), findsNothing);
    expect(find.text('خصم الدفع بـ CliQ'), findsOneWidget);
    expect(cta(tester).label, 'ادفع الآن');
    expect(cta(tester).onPressed, isNotNull);
    // Payment happens in the bank app, so the footnote says so.
    expect(find.text('الدفع بيتم من تطبيق بنكك عبر CliQ'), findsOneWidget);
    expect(find.byIcon(Symbols.account_balance), findsOneWidget);
    // The card option is never shown in the MVP.
    expect(find.byType(SelectableOptionCard), findsOneWidget);
  });

  testWidgets('the name and flag come from the options destination', (
    tester,
  ) async {
    // No slug: nothing but the options says where the package is for.
    await open(tester, '/checkout?package_id=460&days=7');
    expect(find.text('أوروبا'), findsOneWidget);
    final flag = tester.widget<FlagAvatar>(
      find.descendant(
        of: find.byType(OrderSummaryCard),
        matching: find.byType(FlagAvatar),
      ),
    );
    expect(flag.url, isNull);
    expect(flag.icon, Symbols.public);
  });

  testWidgets('without destination, the slug is the fallback', (tester) async {
    await open(
      tester,
      '/checkout?package_id=303&days=30&slug=turkey',
      setup: (c) => c.dropDestination = true,
    );
    expect(find.text('تركيا'), findsOneWidget);
  });

  testWidgets('without destination or slug, the API name is shown', (
    tester,
  ) async {
    await open(
      tester,
      '/checkout?package_id=303&days=30',
      setup: (c) => c.dropDestination = true,
    );
    expect(find.text('تركيا'), findsNothing);
    expect(find.text('Turkey 5GB 30 Days'), findsOneWidget);
  });

  testWidgets('a phone without eSIM shows the warning and still pays', (
    tester,
  ) async {
    await open(
      tester,
      '/checkout?package_id=303&days=30&slug=turkey',
      compat: const CompatState(
        status: CompatStatus.unsupported,
        deviceName: 'Galaxy A14',
      ),
    );
    final row = tester.widget<DeviceCompatRow>(find.byType(DeviceCompatRow));
    expect(row.variant, CompatBannerVariant.unsupported);
    expect(cta(tester).onPressed, isNotNull);
  });

  testWidgets('an unavailable CliQ is disabled with its reason', (
    tester,
  ) async {
    const reasons = {
      901: 'الدفع بـ CliQ مش متاح هلأ. جرّب بعد شوي أو تواصل معنا على واتساب.',
      902: 'الدفع بـ CliQ متاح بس للحسابات برقم أردني.',
      903: 'الدفع بـ CliQ مش متاح لباقات الأردن.',
      904: 'هالباقة ما بتنفع تندفع بـ CliQ.',
      905: 'الدفع بـ CliQ موقّف على حسابك. تواصل معنا على واتساب.',
      906: 'مسموح طلب CliQ واحد باليوم. بتقدر تطلب كمان بكرة.',
    };
    for (final MapEntry(key: id, value: message) in reasons.entries) {
      await open(tester, '/checkout?package_id=$id&days=7');
      final card = cliq(tester);
      expect(card.enabled, isFalse, reason: '$id');
      expect(card.selected, isFalse, reason: '$id');
      expect(card.subtitle, message, reason: '$id');
      expect(find.byType(WhatsAppSupportCard), findsOneWidget, reason: '$id');
      expect(cta(tester).onPressed, isNull, reason: '$id');
    }
  });

  testWidgets('Pay now creates the order, then Complete order opens 06', (
    tester,
  ) async {
    final hold = Completer<void>();
    final (app, checkout) = await open(
      tester,
      '/checkout?package_id=303&days=30&slug=turkey',
      setup: (c) => c.holdOrder = hold,
    );
    await tester.tap(find.text('ادفع الآن'));
    await tester.pump();
    expect(cta(tester).loading, isTrue);
    expect(checkout.orders, 1);

    // A second tap while it's in flight does nothing.
    await tester.tap(find.byType(AppButton).last);
    await tester.pump();
    expect(checkout.orders, 1);

    hold.complete();
    await tester.pumpAndSettle();
    expect(cta(tester).label, 'إتمام الطلب');

    await tester.tap(find.text('إتمام الطلب'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, startsWith('/checkout/pending/'));
    expect(
      tester.widget<PlaceholderPage>(find.byType(PlaceholderPage)).screen,
      '06',
    );
  });

  testWidgets('a failed order shows the message and Pay now again', (
    tester,
  ) async {
    await open(
      tester,
      '/checkout?package_id=303&days=30&slug=turkey',
      setup: (c) => c.failOrder = const ApiException(
        statusCode: 422,
        errorCode: 'currency_unavailable',
        message: 'العملة مش متاحة هلأ',
      ),
    );
    await tester.tap(find.text('ادفع الآن'));
    await tester.pumpAndSettle();
    expect(find.text('العملة مش متاحة هلأ'), findsOneWidget);
    expect(cta(tester).label, 'ادفع الآن');
    expect(cta(tester).onPressed, isNotNull);
  });

  testWidgets('a load error retries', (tester) async {
    final (_, checkout) = await open(
      tester,
      '/checkout?package_id=303&days=30',
      setup: (c) =>
          c.failLoad = const ApiException(errorCode: ApiErrorCode.networkError),
    );
    expect(find.byType(ErrorView), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(checkout.loads, 2);
    expect(find.text('ادفع الآن'), findsOneWidget);
  });

  testWidgets('an unknown package offers Back to store', (tester) async {
    final (app, _) = await open(tester, '/checkout?package_id=999&days=7');
    expect(find.text('هالباقة ما عادت متاحة'), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(app.location, AppRoutes.store);
  });

  testWidgets('days_required offers Back to package', (tester) async {
    final (app, _) = await open(tester, '/checkout?package_id=318');
    expect(find.text('ما قدرنا نفتح هالباقة'), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(app.location, AppRoutes.store);
    expect(find.byType(CheckoutPage), findsNothing);
  });

  testWidgets('Change goes back to the package', (tester) async {
    final (app, _) = await open(
      tester,
      '/checkout?package_id=303&days=30&slug=turkey',
    );
    await tester.tap(find.text('تغيير'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutPage), findsNothing);
    expect(app.location, AppRoutes.store);
  });

  group('promo code', () {
    // 3 GB for 15 days: 9.00 with no package discount, so SAVE10 wins.
    const location = '/checkout?package_id=302&days=15&slug=turkey';
    final field = find.descendant(
      of: find.byType(PromoCodeRow),
      matching: find.byType(TextField),
    );

    Future<void> enter(WidgetTester tester, String code) async {
      if (field.evaluate().isEmpty) {
        await tester.tap(find.text('عندك كود خصم؟'));
        await tester.pumpAndSettle();
      }
      await tester.enterText(field, code);
      await tester.pump();
    }

    Future<void> apply(WidgetTester tester, String code) async {
      await enter(tester, code);
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
    }

    PromoCodeRow row(WidgetTester tester) =>
        tester.widget<PromoCodeRow>(find.byType(PromoCodeRow));

    String total(WidgetTester tester) => tester
        .widget<StickyCtaBar>(find.byType(StickyCtaBar))
        .total!
        .toString();

    testWidgets('starts collapsed; Apply waits for a code', (tester) async {
      final (_, checkout) = await open(tester, location);
      expect(find.text('عندك كود خصم؟'), findsOneWidget);
      expect(field, findsNothing);
      await enter(tester, '   ');
      expect(field, findsOneWidget);
      // Only blanks typed: Apply sends nothing.
      final loads = checkout.loads;
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
      expect(checkout.loads, loads);
    });

    testWidgets('an applied code shows as a chip with its discount line', (
      tester,
    ) async {
      final (_, checkout) = await open(tester, location);
      final before = total(tester);
      await enter(tester, ' save10 ');
      // Typed codes are upper-cased.
      expect(tester.widget<TextField>(field).controller!.text, ' SAVE10 ');
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
      // Trimmed and upper-cased before sending.
      expect(checkout.optionCodes.last, 'SAVE10');
      expect(row(tester).appliedCode, 'SAVE10');
      expect(find.text('SAVE10'), findsOneWidget);
      expect(find.text('إزالة'), findsOneWidget);
      expect(field, findsNothing);
      expect(find.text('خصم الكود'), findsOneWidget);
      expect(total(tester), isNot(before));
    });

    testWidgets('Remove reloads the options without the code', (tester) async {
      final (_, checkout) = await open(tester, location);
      final before = total(tester);
      await apply(tester, 'SAVE10');
      await tester.tap(find.text('إزالة'));
      await tester.pumpAndSettle();
      expect(checkout.optionCodes.last, isNull);
      expect(row(tester).appliedCode, isNull);
      expect(find.text('خصم الكود'), findsNothing);
      expect(total(tester), before);
      // The field is back, empty.
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    });

    testWidgets('a refused code shows its reason as an error', (tester) async {
      final (_, checkout) = await open(tester, location);
      final before = total(tester);
      await apply(tester, 'BADCODE');
      expect(row(tester).appliedCode, isNull);
      expect(row(tester).reason, CouponReason.invalid);
      expect(find.text('هالكود مش صحيح.'), findsOneWidget);
      expect(find.byIcon(Symbols.error), findsOneWidget);
      expect(find.text('خصم الكود'), findsNothing);
      expect(total(tester), before);

      // "Pay now" doesn't send a code that wasn't applied.
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.orderCodes, [null]);
    });

    testWidgets('the informational reasons are worded as information', (
      tester,
    ) async {
      const messages = {
        'PKGBETTER': 'خصم الباقة بوفّرلك أكثر من الكود، فخلّيناه.',
        'NOSAVING': 'هالكود ما بوفّرلك إشي على هالسعر.',
        'FLOOR': 'السعر وصل لأقل حد، فما ضل مجال لخصم الكود.',
      };
      for (final MapEntry(key: code, value: message) in messages.entries) {
        await open(tester, location);
        await apply(tester, code);
        expect(find.text(message), findsOneWidget, reason: code);
        expect(row(tester).reason!.isInformational, isTrue, reason: code);
        expect(find.byIcon(Symbols.info), findsOneWidget, reason: code);
        expect(find.byIcon(Symbols.error), findsNothing, reason: code);
      }
    });

    testWidgets('every coupon reason has an ar and en message', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        final t = lookupAppLocalizations(locale);
        final texts = {
          for (final reason in CouponReason.values)
            couponReasonMessage(t, reason),
        };
        expect(texts, hasLength(CouponReason.values.length));
        expect(texts.every((m) => m.trim().isNotEmpty), isTrue);
      }
    });

    testWidgets('Pay now sends the applied code', (tester) async {
      final (_, checkout) = await open(tester, location);
      await apply(tester, 'SAVE10');
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.orderCodes, ['SAVE10']);
      expect(cta(tester).label, 'إتمام الطلب');
    });

    testWidgets('a coupon error on the order drops the code and reloads', (
      tester,
    ) async {
      final (_, checkout) = await open(tester, location);
      final before = total(tester);
      // LASTUSE applies, but its last use is taken when the order is made.
      await apply(tester, 'LASTUSE');
      expect(row(tester).appliedCode, 'LASTUSE');
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.orderCodes, ['LASTUSE']);
      expect(checkout.optionCodes.last, isNull);
      expect(row(tester).appliedCode, isNull);
      expect(find.text('هالكود خلص، انستخدم لآخر مرة.'), findsOneWidget);
      expect(total(tester), before);
      // The customer taps "Pay now" again, now without the code.
      expect(cta(tester).label, 'ادفع الآن');
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.orderCodes, ['LASTUSE', null]);
      expect(cta(tester).label, 'إتمام الطلب');
    });

    testWidgets('Apply and Pay now are disabled while a request is in flight', (
      tester,
    ) async {
      final hold = Completer<void>();
      final (_, checkout) = await open(tester, location);
      checkout.holdOptions = hold;
      await enter(tester, 'SAVE10');
      await tester.tap(find.text('تطبيق'));
      await tester.pump();
      expect(row(tester).busy, isTrue);
      expect(row(tester).enabled, isFalse);
      expect(cta(tester).onPressed, isNull);
      hold.complete();
      await tester.pumpAndSettle();
      expect(cta(tester).onPressed, isNotNull);

      // And while "Pay now" is in flight, the code can't be removed.
      final order = Completer<void>();
      checkout.holdOrder = order;
      await tester.tap(find.text('ادفع الآن'));
      await tester.pump();
      expect(row(tester).enabled, isFalse);
      final remove = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'إزالة'),
      );
      expect(remove.onPressed, isNull);
      order.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('an Apply that fails keeps the prices and says why', (
      tester,
    ) async {
      final (_, checkout) = await open(tester, location);
      final before = total(tester);
      checkout.failLoad = const ApiException(
        errorCode: ApiErrorCode.networkError,
      );
      await apply(tester, 'SAVE10');
      expect(row(tester).appliedCode, isNull);
      expect(
        find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
        findsOneWidget,
      );
      expect(total(tester), before);
      expect(cta(tester).onPressed, isNotNull);
    });
  });
}
