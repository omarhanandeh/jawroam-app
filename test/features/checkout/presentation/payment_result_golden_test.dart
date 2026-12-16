// Golden images of 06a (payment success, with the install data and while
// it is being prepared) and of the failure page (a rejected CliQ transfer),
// in Arabic and English, at 390×844. 06a is compared with the Stitch frame
// "06a - Payment Success" `fee2d019`; the failure page has no frame.

import 'dart:async';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/pagination.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/checkout/presentation/order_failed_page.dart';
import 'package:jawroam_app/features/checkout/presentation/payment_success_page.dart';
import 'package:jawroam_app/features/esims/data/orders_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// The Turkey flag from Stitch.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

class _Orders implements OrdersRepository {
  _Orders(this.order);

  final Order order;

  @override
  Future<Order> get(int id) async => order;

  @override
  Future<OrderPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    OrderStatus? status,
  }) => throw UnimplementedError();
}

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  /// The order [fixture] as the mock answers it in [locale].
  Future<Order> orderIn(Locale locale, String fixture) {
    // A bundle load cached in an earlier test's fake-async zone never
    // completes in this one.
    rootBundle.clear();
    return MockFixtures(languageCode: () => locale.languageCode)
        .data('$fixture.json', Order.fromOrderData);
  }

  Future<TestApp> open(WidgetTester tester, Locale locale, Order order) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      config: const RemoteAppConfig(
        support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
      ),
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [ordersRepositoryProvider.overrideWithValue(_Orders(order))],
    );
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    await app.go('/store');
    return app;
  }

  Future<void> close(WidgetTester tester, TestApp app) async {
    app.router.go('/store');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  for (final locale in goldenLocales) {
    for (final (fixture, golden) in [
      ('esim_ready', '06a_payment_success'),
      ('esim_ready_preparing', '06a_payment_success_preparing'),
    ]) {
      testWidgets('$golden, ${locale.languageCode}', (tester) async {
        final order = (await tester.runAsync(() => orderIn(locale, fixture)))!;
        final app = await open(tester, locale, order);
        unawaited(app.router.push('/checkout/success/${order.id}'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await pumpUntilPainted(tester);

        await expectLater(
          find.byType(PaymentSuccessPage),
          matchesGoldenFile(goldenFile(golden, locale)),
        );
        // Close the page so a poll timer is cancelled.
        await close(tester, app);
      });
    }

    testWidgets('order failed, ${locale.languageCode}', (tester) async {
      final order = (await tester.runAsync(
        () => orderIn(locale, 'esim_cancelled'),
      ))!;
      final app = await open(tester, locale, order);
      unawaited(app.router.push('/checkout/failed/${order.id}'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await pumpUntilPainted(tester);

      await expectLater(
        find.byType(OrderFailedPage),
        matchesGoldenFile(goldenFile('06_order_failed', locale)),
      );
      await close(tester, app);
    });
  }
}
