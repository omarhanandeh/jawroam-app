// Golden images of checkout, in Arabic and English, at 390×844: 04 with a
// supported phone and 04a with a phone without eSIM. Compared with the
// Stitch frames "04 - Checkout" `bdeb977e` and "04a - Checkout (Not
// Supported)" `16346156`, without the card, Apple Pay and email field (the
// promo row comes with T-3.6).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/memory_session_store.dart';
import '../../../helpers/test_app.dart';

/// The Turkey flag from Stitch 04.
const _turkeySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800">'
    '<rect fill="#E30A17" height="800" width="1200"/>'
    '<circle cx="425" cy="400" fill="#ffffff" r="200"/>'
    '<circle cx="475" cy="400" fill="#E30A17" r="160"/>'
    '<polygon fill="#ffffff" points="583,400 706,440 630,336 630,464 706,360"/>'
    '</svg>';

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

  Future<void> open(
    WidgetTester tester,
    Locale locale,
    CompatState compat,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
    useGoldenPhone(tester);
    final app = await pumpTestApp(
      tester,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [compatStateProvider.overrideWithValue(compat)],
    );
    flagSvgLoader = (_) => const SvgStringLoader(_turkeySvg);
    await app.go('/store');
    // 5 GB for 30 days, with a package discount and the CliQ discount.
    unawaited(app.router.push('/checkout?package_id=303&days=30&slug=turkey'));
    await pumpUntilPainted(tester);
    await tester.pumpAndSettle();
  }

  const cases = {
    '04_checkout': CompatState(
      status: CompatStatus.supported,
      deviceName: 'iPhone 15 Pro',
    ),
    '04a_checkout_not_supported': CompatState(
      status: CompatStatus.unsupported,
      deviceName: 'Galaxy A14',
    ),
  };

  for (final locale in goldenLocales) {
    final lang = locale.languageCode;
    for (final MapEntry(key: name, value: compat) in cases.entries) {
      testWidgets('$name, $lang', (tester) async {
        await open(tester, locale, compat);
        await expectLater(
          find.byType(CheckoutPage),
          matchesGoldenFile(goldenFile(name, locale)),
        );
      });
    }
  }
}
