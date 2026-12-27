import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/locale/locale_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/server_clock.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';
import 'package:jawroam_app/core/widgets/app_top_bar.dart';
import 'package:jawroam_app/core/widgets/copy_row.dart';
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
import 'package:jawroam_app/core/push/push_permission.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_controller.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_errors.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/checkout/presentation/esim_confirmation.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/checkout_sections.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/cliq_details.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/cliq_missing_notice.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/open_order_card.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/promo_code_row.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:jawroam_app/features/esims/presentation/esims_controller.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// Wraps the mock repository: can hold "Pay now" and fail the next load.
class _Checkout implements CheckoutRepository {
  _Checkout(this.inner, this.lookups);

  final CheckoutRepository inner;

  /// The `GET /esims` calls of the lost-response recovery.
  final _Orders lookups;

  /// Creates the order, then loses the answer (a network error).
  bool loseResponse = false;

  /// Creates the order, then fails once with this instead of answering: a
  /// 5xx after the commit, or a 2xx the app couldn't read.
  ApiException? failAfterCreating;

  /// Answered instead of the created order.
  Order? replaceOrder;

  /// Fails once without creating anything, then creates the order when the
  /// lookup numbered [commitAtLookup] starts: the server committed late.
  int? commitAtLookup;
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

  /// The `Idempotency-Key` of every order, in order.
  final keys = <String>[];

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
    required String idempotencyKey,
    String? couponCode,
  }) async {
    orders++;
    keys.add(idempotencyKey);
    orderCodes.add(couponCode);
    await holdOrder?.future;
    final error = failOrder;
    if (error != null) throw error;
    final late = commitAtLookup;
    if (late != null) {
      commitAtLookup = null;
      lookups.beforeList = (call) async {
        if (call != late) return;
        lookups.beforeList = null;
        await inner.createOrder(
          packageId,
          days,
          idempotencyKey: idempotencyKey,
          couponCode: couponCode,
        );
      };
      throw const ApiException(errorCode: ApiErrorCode.networkError);
    }
    final order = await inner.createOrder(
      packageId,
      days,
      idempotencyKey: idempotencyKey,
      couponCode: couponCode,
    );
    if (loseResponse) {
      loseResponse = false;
      throw const ApiException(errorCode: ApiErrorCode.networkError);
    }
    final replace = replaceOrder;
    if (replace != null) return replace;
    final after = failAfterCreating;
    if (after != null) {
      failAfterCreating = null;
      throw after;
    }
    return order;
  }
}

/// Wraps the mock orders repository: counts the lookups and can fail them.
class _Orders implements OrdersRepository {
  OrdersRepository? inner;
  final statuses = <OrderStatus?>[];
  ApiException? failList;

  /// Runs before the list call with this number (1 for the first).
  Future<void> Function(int call)? beforeList;

  /// The ids `get` was asked for.
  final gets = <int>[];

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) async {
    statuses.add(status);
    await beforeList?.call(statuses.length);
    final error = failList;
    if (error != null) {
      failList = null;
      throw error;
    }
    return inner!.list(page: page, perPage: perPage, status: status);
  }

  @override
  Future<Order> get(int id) {
    gets.add(id);
    return inner!.get(id);
  }
}

void main() {
  late User user;

  /// Every `POST /orders` error fixture but the coupon ones (T-3.6), as
  /// the exception the repository throws for it.
  final orderErrors = <String, ApiException>{};
  const orderErrorCodes = [
    'cliq_unavailable',
    'cliq_jordan_only',
    'package_not_supported',
    'cliq_disabled',
    'cliq_daily_limit',
    'currency_unavailable',
    'package_not_found',
    'days_required',
    'validation_failed',
  ];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fixtures = MockFixtures();
    user = await fixtures.data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
    for (final code in orderErrorCodes) {
      final fixture = await fixtures.load('errors/$code.json');
      orderErrors[code] = ApiException.fromResponse(
        statusCode: fixture['http_status'] as int,
        body: fixture['body'],
      );
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, _Checkout)> open(
    WidgetTester tester,
    String location, {
    CompatState compat = const CompatState(status: CompatStatus.supported),
    ValueNotifier<CompatState>? compatSource,
    void Function(_Checkout)? setup,
    bool pushed = true,
    List<Override> overrides = const [],
  }) async {
    final store = MemorySessionStore()
      ..write(StoredSession(token: '7|abc', user: user));
    late _Checkout checkout;
    final lookups = _Orders();
    // A phone screen, so the whole page is built.
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await pumpTestApp(
      tester,
      store: store,
      overrides: [
        ...overrides,
        if (compatSource == null)
          compatStateProvider.overrideWithValue(compat)
        else
          // A check that finishes while checkout is open.
          compatStateProvider.overrideWith((ref) {
            void changed() => ref.invalidateSelf();
            compatSource.addListener(changed);
            ref.onDispose(() => compatSource.removeListener(changed));
            return compatSource.value;
          }),
        ordersRepositoryProvider.overrideWith((ref) {
          return lookups
            ..inner = MockOrdersRepository(
              ref.watch(mockFixturesProvider),
              ref.watch(mockOrderBookProvider),
              signedInPhone: () => ref.read(sessionProvider).user?.phone,
              progression: MockOrderProgression.off,
            );
        }),
        checkoutRepositoryProvider.overrideWith((ref) {
          final inner = MockCheckoutRepository(
            ref.watch(mockFixturesProvider),
            ref.watch(mockOrderBookProvider),
            signedInPhone: () => ref.read(sessionProvider).user?.phone,
          );
          checkout = _Checkout(inner, lookups);
          setup?.call(checkout);
          return checkout;
        }),
      ],
    );
    if (pushed) {
      await app.go('/store');
      unawaited(app.router.push(location));
    } else {
      // Opened after login or from a link: nothing under checkout.
      await app.go(location);
    }
    await tester.pumpAndSettle();
    return (app, checkout);
  }

  EsimConfirmCheckbox esimBox(WidgetTester tester) =>
      tester.widget<EsimConfirmCheckbox>(find.byType(EsimConfirmCheckbox));

  Future<void> tapEsimBox(WidgetTester tester) async {
    await tester.tap(find.text('جهازي بيدعم eSIM *'));
    await tester.pumpAndSettle();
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
    // A warning, never a block: the customer ticks the box (maybe buying
    // for another phone) and pays.
    expect(esimBox(tester).value, isFalse);
    expect(cta(tester).onPressed, isNotNull);
    await tapEsimBox(tester);
    expect(esimBox(tester).value, isTrue);
    expect(cta(tester).onPressed, isNotNull);
  });

  group('جهازي بيدعم eSIM', () {
    const location = '/checkout?package_id=303&days=30&slug=turkey';

    testWidgets('a supported phone starts ticked; unticking disables Pay', (
      tester,
    ) async {
      final (_, checkout) = await open(tester, location);
      expect(esimBox(tester).value, isTrue);
      expect(cta(tester).onPressed, isNotNull);

      await tapEsimBox(tester);
      expect(esimBox(tester).value, isFalse);
      // Still enabled: it asks first instead of paying.
      expect(cta(tester).onPressed, isNotNull);
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsOneWidget);
      expect(checkout.orders, 0);
    });

    testWidgets('an unknown phone starts unticked; ticked, Pay pays at once', (
      tester,
    ) async {
      final (_, checkout) = await open(
        tester,
        location,
        compat: CompatState.unknown,
      );
      expect(esimBox(tester).value, isFalse);
      expect(cta(tester).onPressed, isNotNull);

      await tapEsimBox(tester);
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsNothing);
      expect(checkout.orders, 1);
      // Once the order exists the box can't change.
      expect(esimBox(tester).onChanged, isNull);
    });

    testWidgets('unticked, Pay asks in a sheet; "my phone supports it" ticks '
        'the box and pays', (tester) async {
      final (_, checkout) = await open(
        tester,
        location,
        compat: CompatState.unknown,
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(find.text('تأكد إنه موبايلك بيدعم eSIM'), findsOneWidget);
      expect(
        find.text('الشريحة الإلكترونية بتشتغل بس على الأجهزة اللي بتدعم eSIM.'),
        findsOneWidget,
      );
      // No 04a warning for an unknown phone.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('esim-confirm-sheet')),
          matching: find.byType(DeviceCompatRow),
        ),
        findsNothing,
      );
      expect(checkout.orders, 0);

      await tester.tap(find.text('موبايلي بيدعم، كمّل الدفع'));
      await tester.pumpAndSettle();
      expect(esimBox(tester).value, isTrue);
      expect(checkout.orders, 1);
    });

    testWidgets('a double tap on Pay opens one sheet', (tester) async {
      final (_, checkout) = await open(
        tester,
        location,
        compat: CompatState.unknown,
      );
      // The navigator swallows a second touch until the sheet's first
      // frame, so the button is pressed twice directly.
      final pay = cta(tester).onPressed!;
      pay();
      pay();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsOneWidget);

      // One close leaves no sheet behind, and Pay asks again.
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsNothing);
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsOneWidget);
      expect(checkout.orders, 0);
    });

    testWidgets('closing the sheet neither ticks nor pays', (tester) async {
      final (_, checkout) = await open(
        tester,
        location,
        compat: CompatState.unknown,
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsNothing);
      expect(esimBox(tester).value, isFalse);
      expect(checkout.orders, 0);
    });

    testWidgets('an unsupported phone keeps the 04a warning in the sheet', (
      tester,
    ) async {
      await open(
        tester,
        location,
        compat: const CompatState(
          status: CompatStatus.unsupported,
          deviceName: 'Galaxy A14',
        ),
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      final row = find.descendant(
        of: find.byKey(const ValueKey('esim-confirm-sheet')),
        matching: find.byType(DeviceCompatRow),
      );
      expect(row, findsOneWidget);
      expect(
        tester.widget<DeviceCompatRow>(row).variant,
        CompatBannerVariant.unsupported,
      );
    });

    testWidgets('"check my phone" opens the device check; a supported answer '
        'then ticks the untouched box', (tester) async {
      final source = ValueNotifier(CompatState.unknown);
      addTearDown(source.dispose);
      final (app, checkout) = await open(
        tester,
        location,
        compatSource: source,
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افحص موبايلي'));
      await tester.pumpAndSettle();
      expect(find.byType(DeviceCheckPage), findsOneWidget);
      expect(checkout.orders, 0);

      source.value = const CompatState(status: CompatStatus.supported);
      app.router.pop();
      await tester.pumpAndSettle();
      expect(esimBox(tester).value, isTrue);
      expect(checkout.orders, 0);
    });

    testWidgets('a check that finishes as supported ticks an untouched box, '
        'not one the customer unticked', (tester) async {
      final source = ValueNotifier(CompatState.unknown);
      addTearDown(source.dispose);
      await open(tester, location, compatSource: source);
      expect(esimBox(tester).value, isFalse);
      source.value = const CompatState(status: CompatStatus.supported);
      await tester.pumpAndSettle();
      expect(esimBox(tester).value, isTrue);

      // Unticked by the customer: a later answer doesn't change it.
      await tapEsimBox(tester);
      source.value = CompatState.unknown;
      await tester.pumpAndSettle();
      source.value = const CompatState(status: CompatStatus.supported);
      await tester.pumpAndSettle();
      expect(esimBox(tester).value, isFalse);
    });

    testWidgets('is one checkbox for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, location, compat: CompatState.unknown);
      final box = find.bySemanticsLabel('جهازي بيدعم eSIM');
      expect(box, findsOneWidget);
      expect(
        tester.getSemantics(box),
        matchesSemantics(
          label: 'جهازي بيدعم eSIM',
          hasCheckedState: true,
          isChecked: false,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('شو يعني؟ opens the device check', (tester) async {
      await open(tester, location, compat: CompatState.unknown);
      await tester.tap(find.text('شو يعني؟'));
      await tester.pumpAndSettle();
      expect(find.byType(DeviceCheckPage), findsOneWidget);
    });

    test('the customer’s answer wins over the check', () {
      const supported = CompatState(status: CompatStatus.supported);
      const unsupported = CompatState(status: CompatStatus.unsupported);
      expect(esimConfirmed(null, supported), isTrue);
      expect(esimConfirmed(null, CompatState.unknown), isFalse);
      expect(esimConfirmed(null, unsupported), isFalse);
      expect(esimConfirmed(false, supported), isFalse);
      expect(esimConfirmed(true, unsupported), isTrue);
    });
  });

  group('back button', () {
    const location = '/checkout?package_id=303&days=30&slug=turkey';
    Finder back() => find.byType(AppBackButton);

    testWidgets('goes back to the page under checkout', (tester) async {
      final (app, _) = await open(tester, location);
      expect(back(), findsOneWidget);
      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutPage), findsNothing);
      expect(app.location, AppRoutes.store);
    });

    testWidgets('with nothing under it, opens the package page', (
      tester,
    ) async {
      final (app, _) = await open(tester, location, pushed: false);
      expect(back(), findsOneWidget);
      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutPage), findsNothing);
      expect(app.location, '/store/country/turkey?package_id=303');
    });

    testWidgets('without a slug, opens the store', (tester) async {
      final (app, _) = await open(
        tester,
        '/checkout?package_id=303&days=30',
        pushed: false,
      );
      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(app.location, AppRoutes.store);
    });

    testWidgets('its arrow points to the start side', (tester) async {
      await open(tester, location);
      // RTL: the button sits on the right.
      expect(
        tester.getCenter(back()).dx,
        greaterThan(tester.view.physicalSize.width / 2),
      );
    });
  });

  testWidgets('an unavailable CliQ is disabled with its reason', (
    tester,
  ) async {
    const reasons = {
      901: 'الدفع بـ CliQ مش متاح هلأ. جرّب بعد شوي أو تواصل معنا على واتساب.',
      902: 'الدفع بـ CliQ متاح بس للحسابات برقم أردني.',
      904: 'هالباقة ما بتنفع تندفع بـ CliQ.',
      905: 'الدفع بـ CliQ موقّف على حسابك. تواصل معنا على واتساب.',
      906: 'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.',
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
    expect(find.byType(PaymentPendingPage), findsOneWidget);
    // The order is the customer's own new one: 06 may ask for notifications.
    expect(app.container.read(ownNewOrdersProvider), {
      int.parse(app.router.state.uri.pathSegments.last),
    });
    // Leave 06, which cancels its poll timer.
    app.router.go('/store');
    await tester.pumpAndSettle();
  });

  testWidgets('a created order makes an opened شرائحي read its list again', (
    tester,
  ) async {
    final (app, checkout) = await open(
      tester,
      '/checkout?package_id=302&days=15&slug=turkey',
    );
    // The tab was opened before the purchase: its list is alive.
    final sub = app.container.listen(esimsControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await tester.pumpAndSettle();
    final before = checkout.lookups.statuses.length;
    await tester.tap(find.text('ادفع الآن'));
    await tester.pumpAndSettle();
    expect(cta(tester).label, 'إتمام الطلب');
    // The whole list (no status filter), not the recovery lookup.
    expect(checkout.lookups.statuses.sublist(before), [null]);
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
      expect(
        find.text('هالكود خلص، انستخدم لآخر مرة. بتقدر تكمّل بدونه.'),
        findsOneWidget,
      );
      expect(total(tester), before);
      // The customer taps "Pay now" again, now without the code.
      expect(cta(tester).label, 'ادفع الآن');
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.orderCodes, ['LASTUSE', null]);
      expect(checkout.keys.toSet(), hasLength(1));
      expect(cta(tester).label, 'إتمام الطلب');
    });

    testWidgets('used up or over the customer’s limit on the order: says so in '
        'view, and Pay now goes on without the code', (tester) async {
      const messages = {
        'coupon_used_up': 'هالكود خلص، انستخدم لآخر مرة. بتقدر تكمّل بدونه.',
        'coupon_customer_limit': 'استخدمت هالكود قبل، وما بتقدر تستخدمه كمان مرة. بتقدر تكمّل بدونه.',
      };
      for (final MapEntry(key: code, value: message) in messages.entries) {
        final (_, checkout) = await open(tester, location);
        await apply(tester, 'SAVE10');
        // A short phone: the promo field starts below the fold.
        tester.view.physicalSize = const Size(390, 700);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
        await tester.pumpAndSettle();
        checkout.failOrder = ApiException(statusCode: 422, errorCode: code);
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(find.text(message).hitTestable(), findsOneWidget, reason: code);
        expect(row(tester).appliedCode, isNull, reason: code);

        checkout.failOrder = null;
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(checkout.orderCodes, ['SAVE10', null], reason: code);
        expect(cta(tester).label, 'إتمام الطلب', reason: code);
      }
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

  group('CliQ details (04b)', () {
    const location = '/checkout?package_id=302&days=15&slug=turkey';

    testWidgets('the CliQ card expands with what to transfer', (tester) async {
      await open(tester, location);
      expect(find.byType(CliqDetailsView), findsNothing);
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();

      final card = tester.widget<SelectableOptionCard>(
        find.byType(SelectableOptionCard),
      );
      expect(card.selected, isTrue);
      expect(find.byType(CliqDetailsView), findsOneWidget);
      final rows = tester
          .widgetList<CopyRow>(find.byType(CopyRow))
          .map((r) => (r.label, r.clipboardText))
          .toList();
      expect(rows.map((r) => r.$1), ['اسم المستخدم (CliQ Alias)', 'المبلغ']);
      expect(rows[0].$2, 'JAWROAM');
      expect(rows[1].$2, '8.55');
      expect(find.text('حوّل المبلغ بالزبط'), findsOneWidget);
      expect(find.text('افتح تطبيق بنكك واختار تحويل CliQ'), findsOneWidget);
      expect(
        find.text('حوّل المبلغ على ${ltrIsolate('JAWROAM')}'),
        findsOneWidget,
      );
      // `payment_ref` is not for display (API.md §2.4).
      expect(find.textContaining('المرجع'), findsNothing);
      expect(find.textContaining('الملاحظات'), findsNothing);
      expect(
        find.text('بعد التحويل، ارجع هون واكبس إتمام الطلب'),
        findsOneWidget,
      );
      expect(find.text('في حد لعدد طلبات CliQ باليوم.'), findsOneWidget);
      // No countdown: a CliQ order doesn't expire.
      expect(find.byIcon(Symbols.schedule), findsNothing);
      expect(find.textContaining('دقيقة'), findsNothing);

      expect(cta(tester).label, 'إتمام الطلب');
      expect(cta(tester).leadingIcon, Symbols.check);
      // The promo code is locked once the order exists.
      expect(
        tester.widget<PromoCodeRow>(find.byType(PromoCodeRow)).enabled,
        isFalse,
      );
    });
  });

  testWidgets('an order without its CliQ details says so, with WhatsApp, '
      'instead of an empty payment screen', (tester) async {
    // The server has no CliQ number set: the order comes without `cliq`.
    // An asset cached by an earlier test never loads in this one.
    rootBundle.clear();
    final broken = (await tester.runAsync(
      () => MockFixtures().data('orders_create.json', (d) {
        final order = Map<String, dynamic>.from(d['order'] as Map);
        order['cliq'] = null;
        return Order.fromJson(order);
      }),
    ))!;
    final (app, checkout) = await open(
      tester,
      '/checkout?package_id=302&days=15&slug=turkey',
    );
    checkout.replaceOrder = broken;
    await tester.tap(find.text('ادفع الآن'));
    await tester.pumpAndSettle();

    expect(find.byType(CliqDetailsView), findsNothing);
    expect(find.byType(CliqMissingNotice), findsOneWidget);
    expect(find.text('ما قدرنا نعرض تفاصيل التحويل'), findsOneWidget);
    expect(find.byType(WhatsAppSupportCard), findsOneWidget);
    // Not "Complete order" (06 would say the transfer is awaited).
    expect(find.text('إتمام الطلب'), findsNothing);
    expect(cta(tester).label, 'متابعة الطلب');
    await tester.tap(find.text('متابعة الطلب'));
    // Order details may keep animating (a skeleton or a pulse).
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.router.state.uri.path, '/esims/${broken.id}');
    app.router.go('/store');
    await tester.pumpAndSettle();
  });

  group('Idempotency-Key and repeated purchases', () {
    const location = '/checkout?package_id=302&days=15&slug=turkey';

    /// The fixture order, changed by [edit].
    Future<Order> fixtureOrder(
      WidgetTester tester,
      void Function(Map<String, dynamic>) edit,
    ) async {
      rootBundle.clear();
      return (await tester.runAsync(
        () => MockFixtures().data('orders_create.json', (d) {
          final order = Map<String, dynamic>.from(d['order'] as Map);
          edit(order);
          return Order.fromJson(order);
        }),
      ))!;
    }

    testWidgets('one UUID v4 for every retry of a checkout', (tester) async {
      final (_, checkout) = await open(
        tester,
        location,
        setup: (c) =>
            c.failOrder = const ApiException.serverError(statusCode: 500),
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      checkout.failOrder = null;
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(checkout.keys, hasLength(2));
      expect(checkout.keys.toSet(), hasLength(1));
      expect(
        checkout.keys.first,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
    });

    testWidgets('leaving and coming back, or other days, is a new key', (
      tester,
    ) async {
      final (app, checkout) = await open(
        tester,
        '/checkout?package_id=318&days=7',
        setup: (c) => c.failOrder = const ApiException(
          statusCode: 503,
          errorCode: 'currency_unavailable',
        ),
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      for (final days in [7, 3]) {
        app.router.pop();
        await tester.pumpAndSettle();
        unawaited(app.router.push('/checkout?package_id=318&days=$days'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
      }
      expect(checkout.keys, hasLength(3));
      expect(checkout.keys.toSet(), hasLength(3));
    });

    testWidgets('buying the same package again shows the first order at its '
        'own price', (tester) async {
      final (app, _) = await open(tester, location);
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      app.router.pop();
      await tester.pumpAndSettle();
      unawaited(app.router.push(location));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عندك كود خصم؟'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(PromoCodeRow),
          matching: find.byType(TextField),
        ),
        'SAVE10',
      );
      await tester.pump();
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
      expect(find.text('خصم الكود'), findsOneWidget);

      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      final book = app.container.read(mockOrderBookProvider);
      expect(book.created, hasLength(1));
      expect(find.byType(CliqDetailsView), findsOneWidget);
      // 8.55, not the 7.69 the code gave: the order was made without it.
      expect(
        tester.widget<StickyCtaBar>(find.byType(StickyCtaBar)).total!.amount,
        8.55,
      );
      expect(find.text('خصم الكود'), findsNothing);
    });

    for (final (status, path) in const [
      ('processing', '/checkout/pending/'),
      ('ready', '/checkout/success/'),
      ('cancelled', '/checkout/failed/'),
    ]) {
      testWidgets('a returned order that is $status opens its own screen, not '
          'the transfer details', (tester) async {
        final order = await fixtureOrder(tester, (o) => o['status'] = status);
        final (app, checkout) = await open(tester, location);
        checkout.replaceOrder = order;
        await tester.tap(find.text('ادفع الآن'));
        // The status pages may keep animating.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(app.router.state.uri.path, '$path${order.id}');
        expect(find.byType(CliqDetailsView), findsNothing);
        app.router.go('/store');
        await tester.pumpAndSettle();
      });
    }
  });

  group('POST /orders errors', () {
    const location = '/checkout?package_id=302&days=15&slug=turkey';
    const blockedMessages = {
      'cliq_unavailable':
          'الدفع بـ CliQ مش متاح هلأ. جرّب بعد شوي أو تواصل معنا على واتساب.',
      'cliq_jordan_only': 'الدفع بـ CliQ متاح بس للحسابات برقم أردني.',
      'package_not_supported': 'هالباقة ما بتنفع تندفع بـ CliQ.',
      'cliq_disabled': 'الدفع بـ CliQ موقّف على حسابك. تواصل معنا على واتساب.',
      'cliq_daily_limit': 'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.',
    };

    Future<_Checkout> fail(WidgetTester tester, ApiException error) async {
      final (_, checkout) = await open(
        tester,
        location,
        setup: (c) => c.failOrder = error,
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      return checkout;
    }

    Finder retry() => find.widgetWithText(AppButton, 'جرّب مرة ثانية');

    /// 429 `cliq_daily_limit` with [data] (API.md §6.2).
    ApiException dailyLimit(Map<String, dynamic> data) => ApiException(
      statusCode: 429,
      errorCode: 'cliq_daily_limit',
      data: data,
    );
    final noOpenOrder = dailyLimit({'order_id': null, 'status': null});

    test('every POST /orders error fixture is covered', () {
      expect(orderErrors.keys, orderErrorCodes);
      expect({
        ...blockedMessages.keys,
        'currency_unavailable',
        'package_not_found',
        'days_required',
        'validation_failed',
      }, orderErrorCodes.toSet());
    });

    testWidgets('the CliQ refusals and the daily limit disable CliQ', (
      tester,
    ) async {
      for (final MapEntry(key: code, value: message)
          in blockedMessages.entries) {
        // The daily limit here has nothing to open (its own tests follow).
        final checkout = await fail(
          tester,
          code == 'cliq_daily_limit' ? noOpenOrder : orderErrors[code]!,
        );
        expect(find.byType(OpenOrderCard), findsNothing, reason: code);
        final card = tester.widget<SelectableOptionCard>(
          find.byType(SelectableOptionCard),
        );
        expect(card.subtitle, message, reason: code);
        expect(card.enabled, isFalse, reason: code);
        expect(cta(tester).onPressed, isNull, reason: code);
        expect(retry(), findsNothing, reason: code);
        expect(find.byType(WhatsAppSupportCard), findsOneWidget, reason: code);
        // Nothing retries on its own.
        await tester.pump(const Duration(minutes: 1));
        expect(checkout.orders, 1, reason: code);
      }
    });

    testWidgets('currency_unavailable says try later, with retry', (
      tester,
    ) async {
      final checkout = await fail(tester, orderErrors['currency_unavailable']!);
      expect(find.text('الدفع مش متاح هلأ. جرّب كمان شوي.'), findsOneWidget);
      expect(cta(tester).onPressed, isNotNull);
      checkout.failOrder = null;
      await tester.tap(retry());
      await tester.pumpAndSettle();
      expect(checkout.orders, 2);
      expect(cta(tester).label, 'إتمام الطلب');
    });

    testWidgets('retry after the box was unticked asks in the sheet, then '
        'pays', (tester) async {
      final checkout = await fail(tester, orderErrors['currency_unavailable']!);
      checkout.failOrder = null;
      await tapEsimBox(tester);
      expect(esimBox(tester).value, isFalse);

      await tester.ensureVisible(retry());
      await tester.tap(retry());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('esim-confirm-sheet')), findsOneWidget);
      expect(checkout.orders, 1);

      await tester.tap(find.text('موبايلي بيدعم، كمّل الدفع'));
      await tester.pumpAndSettle();
      expect(checkout.orders, 2);
      expect(cta(tester).label, 'إتمام الطلب');
    });

    testWidgets('package_not_found offers Back to store', (tester) async {
      final (app, _) = await open(
        tester,
        location,
        setup: (c) => c.failOrder = orderErrors['package_not_found'],
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(find.text('هالباقة ما عادت متاحة'), findsOneWidget);
      expect(cta(tester).onPressed, isNull);
      await tester.tap(find.widgetWithText(AppButton, 'ارجع للمتجر'));
      await tester.pumpAndSettle();
      expect(app.location, AppRoutes.store);
      expect(find.byType(CheckoutPage), findsNothing);
    });

    testWidgets('days_required and validation_failed offer Back to package', (
      tester,
    ) async {
      for (final code in ['days_required', 'validation_failed']) {
        final (app, _) = await open(
          tester,
          location,
          setup: (c) => c.failOrder = orderErrors[code],
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(
          find.text('صار خطأ بتفاصيل الطلب. ارجع للباقة واختارها من جديد.'),
          findsOneWidget,
          reason: code,
        );
        expect(cta(tester).onPressed, isNull, reason: code);
        await tester.tap(find.widgetWithText(AppButton, 'ارجع للباقة'));
        await tester.pumpAndSettle();
        expect(find.byType(CheckoutPage), findsNothing, reason: code);
        expect(app.location, AppRoutes.store, reason: code);
      }
    });

    testWidgets(
      'an unknown code shows the server message, retry and WhatsApp',
      (tester) async {
        final checkout = await fail(
          tester,
          const ApiException(
            statusCode: 500,
            errorCode: 'something_new',
            message: 'صار عنا خلل، جرّب بعد شوي',
          ),
        );
        expect(find.text('صار عنا خلل، جرّب بعد شوي'), findsOneWidget);
        expect(find.text('ما قدرنا نعمل الطلب'), findsOneWidget);
        expect(find.byType(WhatsAppSupportCard), findsOneWidget);
        expect(retry(), findsOneWidget);
        checkout.failOrder = null;
        await tester.tap(retry());
        await tester.pumpAndSettle();
        expect(cta(tester).label, 'إتمام الطلب');
      },
    );

    testWidgets('an unknown code without a message is generic', (tester) async {
      await fail(tester, const ApiException(errorCode: 'something_new'));
      final message = lookupAppLocalizations(const Locale('ar'))
          .errorGenericMessage;
      expect(find.text(message), findsOneWidget);
    });

    testWidgets('a lost response opens the order it created', (tester) async {
      final (app, checkout) = await open(
        tester,
        location,
        setup: (c) => c.loseResponse = true,
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      // One POST, then the lookup found it: no second order.
      expect(checkout.orders, 1);
      expect(checkout.lookups.statuses, [OrderStatus.awaitingPayment]);
      expect(find.byType(CliqDetailsView), findsOneWidget);
      expect(cta(tester).label, 'إتمام الطلب');
      await tester.tap(find.text('إتمام الطلب'));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, '/checkout/pending/1301');
      // Leave 06, which cancels its poll timer.
      app.router.go('/store');
      await tester.pumpAndSettle();
    });

    testWidgets('offline: retry looks for the order before posting again', (
      tester,
    ) async {
      final (_, checkout) = await open(
        tester,
        location,
        setup: (c) {
          c.failOrder = const ApiException(
            errorCode: ApiErrorCode.networkError,
          );
          c.lookups.failList = const ApiException(
            errorCode: ApiErrorCode.networkError,
          );
        },
      );
      await tester.tap(find.text('ادفع الآن'));
      await tester.pumpAndSettle();
      expect(
        find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
        findsOneWidget,
      );
      expect(checkout.lookups.statuses, hasLength(1));

      checkout.failOrder = null;
      await tester.tap(retry());
      await tester.pumpAndSettle();
      // It looked again (the first lookup failed), found nothing, posted.
      expect(checkout.lookups.statuses, hasLength(2));
      expect(checkout.orders, 2);
      expect(cta(tester).label, 'إتمام الطلب');
    });

    group('cliq_daily_limit with today’s open order', () {
      testWidgets('this package’s unpaid order opens in place, with its '
          'transfer details', (tester) async {
        // The fixture's 429 names order 1201: package 302, awaiting payment.
        final checkout = await fail(tester, orderErrors['cliq_daily_limit']!);
        expect(checkout.lookups.gets, [1201]);
        expect(find.byType(CliqDetailsView), findsOneWidget);
        expect(find.text('JAWROAM'), findsOneWidget);
        expect(find.text('482913'), findsNothing);
        expect(find.byType(OpenOrderCard), findsNothing);
        expect(cta(tester).label, 'إتمام الطلب');
        expect(checkout.orders, 1);
      });

      testWidgets('another package’s order is offered, and opens with its '
          'transfer details', (tester) async {
        final (app, checkout) = await open(
          tester,
          '/checkout?package_id=301&days=7&slug=turkey',
          setup: (c) => c.failOrder = orderErrors['cliq_daily_limit'],
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(find.byType(CliqDetailsView), findsNothing);
        expect(cliq(tester).enabled, isFalse);
        expect(cta(tester).onPressed, isNull);
        expect(find.text('عندك طلب CliQ مفتوح اليوم'), findsOneWidget);
        expect(
          find.text('لسا ما حوّلت؟ افتح طلبك وبتلاقي تفاصيل التحويل.'),
          findsOneWidget,
        );
        expect(checkout.orders, 1);

        await tester.tap(find.byKey(const ValueKey('checkoutOpenOrder')));
        await tester.pumpAndSettle();
        expect(app.router.state.uri.toString(), '/esims/1201?pay=1');
        expect(find.byType(CheckoutPage), findsNothing);
        // The transfer details are already open.
        expect(find.byKey(const ValueKey('orderCliqDetails')), findsOneWidget);
        expect(find.byType(CliqDetailsView), findsOneWidget);
      });

      testWidgets('an order being processed is offered without payment '
          'details', (tester) async {
        final (app, _) = await open(
          tester,
          location,
          setup: (c) => c.failOrder = dailyLimit({
            'order_id': 1202,
            'status': 'processing',
          }),
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(
          find.text('وصلنا تحويلك وعم نجهّز شريحتك. افتح طلبك وتابعه.'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('checkoutOpenOrder')));
        await tester.pumpAndSettle();
        expect(app.router.state.uri.toString(), '/esims/1202');
      });

      testWidgets('an order that can’t be loaded is still offered by its id', (
        tester,
      ) async {
        final (app, _) = await open(
          tester,
          location,
          setup: (c) => c.failOrder = dailyLimit({
            'order_id': 4242,
            'status': 'awaiting_payment',
          }),
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(find.byType(OpenOrderCard), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('checkoutOpenOrder')));
        await tester.pumpAndSettle();
        expect(app.router.state.uri.toString(), '/esims/4242?pay=1');
      });

      testWidgets('the options’ open_order shows the card before Pay now', (
        tester,
      ) async {
        final (app, checkout) = await open(
          tester,
          '/checkout?package_id=906&days=7',
        );
        expect(cliq(tester).enabled, isFalse);
        expect(
          cliq(tester).subtitle,
          'وصلت للحد اليومي لطلبات CliQ. بتقدر تطلب كمان بكرة.',
        );
        expect(find.text('عندك طلب CliQ مفتوح اليوم'), findsOneWidget);
        expect(find.byType(WhatsAppSupportCard), findsOneWidget);
        expect(cta(tester).onPressed, isNull);
        expect(checkout.orders, 0);
        await tester.tap(find.byKey(const ValueKey('checkoutOpenOrder')));
        await tester.pumpAndSettle();
        expect(app.router.state.uri.toString(), '/esims/1201?pay=1');
        expect(find.byType(CliqDetailsView), findsOneWidget);
      });

      testWidgets('the card reads in English too', (tester) async {
        final (app, _) = await open(tester, '/checkout?package_id=906&days=7');
        await app.container
            .read(localeProvider.notifier)
            .setLocale(const Locale('en'));
        await tester.pumpAndSettle();
        expect(find.text('You have an open CliQ order today'), findsOneWidget);
        expect(find.text('Open the order'), findsOneWidget);
      });
    });

    group('an answer that may have created the order', () {
      test('mayHaveCreated', () {
        bool may(String code, [int? status]) =>
            CheckoutController.mayHaveCreated(
              ApiException(errorCode: code, statusCode: status),
            );
        expect(may(ApiErrorCode.networkError), isTrue);
        expect(may(ApiErrorCode.cancelled), isTrue);
        expect(may(ApiErrorCode.serverError, 500), isTrue);
        expect(may(ApiErrorCode.serverError, 502), isTrue);
        expect(may(ApiErrorCode.serverError, 524), isTrue);
        // A 201 whose body the app couldn't read.
        expect(may(ApiErrorCode.serverError, 201), isTrue);
        // Refused before anything was created.
        expect(may(ApiErrorCode.maintenance, 503), isFalse);
        expect(may('currency_unavailable', 503), isFalse);
        expect(may('cliq_daily_limit', 429), isFalse);
        expect(may('cliq_disabled', 409), isFalse);
        expect(may(ApiErrorCode.validationFailed, 422), isFalse);
        expect(may(ApiErrorCode.unauthenticated, 401), isFalse);
        expect(may('something_new'), isFalse);
      });

      for (final (name, error) in const [
        ('a 500 after the commit', ApiException.serverError(statusCode: 500)),
        ('a proxy’s 502 page', ApiException.serverError(statusCode: 502)),
        ('an unreadable 201', ApiException.serverError(statusCode: 201)),
      ]) {
        testWidgets('$name opens the order it created', (tester) async {
          final (_, checkout) = await open(
            tester,
            location,
            setup: (c) => c.failAfterCreating = error,
          );
          await tester.tap(find.text('ادفع الآن'));
          await tester.pumpAndSettle();
          expect(checkout.orders, 1);
          expect(checkout.lookups.statuses, [OrderStatus.awaitingPayment]);
          expect(find.byType(CliqDetailsView), findsOneWidget);
          expect(cta(tester).label, 'إتمام الطلب');
        });
      }

      testWidgets('an order the server commits late is found by a later '
          'lookup', (tester) async {
        final (_, checkout) = await open(
          tester,
          location,
          setup: (c) => c.commitAtLookup = 3,
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pump();
        // The first lookup finds nothing; the page keeps waiting.
        await tester.pump(const Duration(seconds: 1));
        expect(cta(tester).loading, isTrue);
        await tester.pumpAndSettle();
        expect(checkout.lookups.statuses, hasLength(3));
        expect(checkout.orders, 1);
        expect(find.byType(CliqDetailsView), findsOneWidget);
      });

      testWidgets('nothing found: the error shows, and Pay now looks again '
          'before posting', (tester) async {
        final (_, checkout) = await open(
          tester,
          location,
          setup: (c) =>
              c.failOrder = const ApiException.serverError(statusCode: 500),
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(
          checkout.lookups.statuses,
          hasLength(CheckoutController.lookupDelays.length),
        );
        expect(retry(), findsOneWidget);
        expect(checkout.orders, 1);

        checkout.failOrder = null;
        await tester.tap(retry());
        await tester.pumpAndSettle();
        // One more lookup, which loaded without the order: then the POST.
        expect(
          checkout.lookups.statuses,
          hasLength(CheckoutController.lookupDelays.length + 1),
        );
        expect(checkout.orders, 2);
        expect(cta(tester).label, 'إتمام الطلب');
      });

      testWidgets('while the lookup can’t get through, no new order is '
          'posted', (tester) async {
        const offline = ApiException(errorCode: ApiErrorCode.networkError);
        final (_, checkout) = await open(
          tester,
          location,
          setup: (c) {
            c.loseResponse = true;
            c.lookups.failList = offline;
          },
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        // Offline: the lookup stopped after its first try.
        expect(checkout.lookups.statuses, hasLength(1));
        expect(checkout.orders, 1);

        // Still offline: Pay now only looks, and says so.
        checkout.lookups.failList = offline;
        await tester.tap(retry());
        await tester.pumpAndSettle();
        expect(checkout.lookups.statuses, hasLength(2));
        expect(checkout.orders, 1);
        expect(
          find.text('تأكد من اتصالك بالإنترنت وجرّب مرة ثانية'),
          findsOneWidget,
        );

        // Back online: the order is found, and never posted twice.
        await tester.tap(retry());
        await tester.pumpAndSettle();
        expect(checkout.orders, 1);
        expect(find.byType(CliqDetailsView), findsOneWidget);
      });

      testWidgets('the order is matched on the server’s clock, not the '
          'phone’s', (tester) async {
        // The phone's clock is an hour fast: the server (and the order's
        // created_at) is an hour behind it.
        DateTime server() =>
            DateTime.now().toUtc().subtract(const Duration(hours: 1));
        final (_, checkout) = await open(
          tester,
          location,
          setup: (c) => c.loseResponse = true,
          overrides: [
            mockOrderBookProvider.overrideWith(
              (ref) => MockOrderBook(now: server),
            ),
            serverClockProvider.overrideWith(
              (ref) => ServerClock()..sync(server()),
            ),
          ],
        );
        await tester.tap(find.text('ادفع الآن'));
        await tester.pumpAndSettle();
        expect(checkout.orders, 1);
        expect(find.byType(CliqDetailsView), findsOneWidget);
      });
    });
  });
}
