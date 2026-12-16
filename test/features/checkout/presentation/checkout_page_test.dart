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
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/features/checkout/data/checkout_repository.dart';
import 'package:jawroam_app/features/checkout/data/mock_order_book.dart';
import 'package:jawroam_app/features/checkout/domain/checkout_options.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// Wraps the mock repository: can hold "Pay now" and fail the next load.
class _Checkout implements CheckoutRepository {
  _Checkout(this.inner);

  final CheckoutRepository inner;
  ApiException? failLoad;
  ApiException? failOrder;
  Completer<void>? holdOrder;
  int loads = 0;
  int orders = 0;

  @override
  Future<CheckoutOptions> options(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    loads++;
    final error = failLoad;
    if (error != null) {
      failLoad = null;
      throw error;
    }
    return inner.options(packageId, days, couponCode: couponCode);
  }

  @override
  Future<Order> createOrder(
    int packageId,
    int? days, {
    String? couponCode,
  }) async {
    orders++;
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
    // The card option is never shown in the MVP.
    expect(find.byType(SelectableOptionCard), findsOneWidget);
  });

  testWidgets('without slug the API name is shown', (tester) async {
    await open(tester, '/checkout?package_id=303&days=30');
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(find.text('تركيا'), findsNothing);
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
      setup: (c) => c.failLoad = const ApiException(
        errorCode: ApiErrorCode.networkError,
      ),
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
}
