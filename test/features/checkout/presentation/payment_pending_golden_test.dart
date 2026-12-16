// Golden images of 06 (order received, CliQ pending), in Arabic and English,
// at 390×844. Compared with the Stitch frame "06a - Payment Pending"
// `11114167` (06 in PLAN §1.3), with the new subtitle and without the
// "usually under a minute" line.

import 'dart:async';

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
import 'package:jawroam_app/features/checkout/presentation/payment_pending_page.dart';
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

  /// The awaiting-payment order as the mock answers it in [locale].
  Future<Order> orderIn(Locale locale) =>
      MockFixtures(languageCode: () => locale.languageCode)
          .data('esim_awaiting_payment.json', Order.fromOrderData);

  for (final locale in goldenLocales) {
    testWidgets('06 order received, ${locale.languageCode}', (tester) async {
      final order = (await tester.runAsync(() => orderIn(locale)))!;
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
      unawaited(app.router.push('/checkout/pending/${order.id}'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await pumpUntilPainted(tester);

      await expectLater(
        find.byType(PaymentPendingPage),
        matchesGoldenFile(goldenFile('06_order_received', locale)),
      );

      // Close the page so its poll timer is cancelled.
      app.router.go('/store');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
