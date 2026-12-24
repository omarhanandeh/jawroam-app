// Golden images of checkout, in Arabic and English, at 390×844: 04 with a
// supported phone ("جهازي بيدعم eSIM" ticked), 04a with a phone without
// eSIM and an unknown phone (both unticked, "ادفع الآن" disabled). Compared with the
// Stitch frames "04 - Checkout" `bdeb977e` and "04a - Checkout (Not
// Supported)" `16346156`, without the card, Apple Pay and email field; the
// promo row applied and refused, scrolled to the bottom; CliQ blocked by
// the daily limit with the open-order card; and 04b (Stitch
// `17667204`) without its countdown.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/flag_avatar.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/checkout/presentation/widgets/promo_code_row.dart';
import 'package:jawroam_app/features/device_check/domain/compat_state.dart';
import 'package:material_symbols_icons/symbols.dart';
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
    CompatState compat, {
    String location = '/checkout?package_id=303&days=30&slug=turkey',
  }) async {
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
    // By default 5 GB for 30 days, with a package discount and the CliQ
    // discount.
    unawaited(app.router.push(location));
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
    // No frame: "جهازي بيدعم eSIM" unticked ("ادفع الآن" still enabled: it
    // asks in a sheet).
    '04_checkout_esim_unknown': CompatState.unknown,
  };

  /// Opens 3 GB for 15 days (no package discount), applies [code] and
  /// scrolls to the bottom.
  Future<void> promo(WidgetTester tester, Locale locale, String code) async {
    await open(
      tester,
      locale,
      cases.values.first,
      location: '/checkout?package_id=302&days=15&slug=turkey',
    );
    await tester.tap(find.byIcon(Symbols.expand_more));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(PromoCodeRow),
        matching: find.byType(TextField),
      ),
      code,
    );
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(PromoCodeRow),
        matching: find.text(locale.languageCode == 'ar' ? 'تطبيق' : 'Apply'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
  }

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

    // No frame: "ادفع الآن" with the box unticked asks in a sheet; an
    // unsupported phone keeps the 04a warning in it.
    for (final (name, compat) in [
      ('04_esim_confirm_sheet', CompatState.unknown),
      ('04a_esim_confirm_sheet', cases['04a_checkout_not_supported']!),
    ]) {
      testWidgets('$name, $lang', (tester) async {
        await open(tester, locale, compat);
        await tester.tap(
          find.text(locale.languageCode == 'ar' ? 'ادفع الآن' : 'Pay now'),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(goldenFile(name, locale)),
        );
      });
    }

    testWidgets('04b CliQ details, $lang', (tester) async {
      await open(
        tester,
        locale,
        cases.values.first,
        location: '/checkout?package_id=302&days=15&slug=turkey',
      );
      await tester.tap(
        find.text(locale.languageCode == 'ar' ? 'ادفع الآن' : 'Pay now'),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CheckoutPage),
        matchesGoldenFile(goldenFile('04b_cliq_details', locale)),
      );
    });

    // No frame: CliQ blocked by the daily limit, with today's open order.
    testWidgets('04 open CliQ order, $lang', (tester) async {
      await open(
        tester,
        locale,
        cases.values.first,
        location: '/checkout?package_id=906&days=7',
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CheckoutPage),
        matchesGoldenFile(goldenFile('04_open_cliq_order', locale)),
      );
    });

    testWidgets('04 promo code applied, $lang', (tester) async {
      await promo(tester, locale, 'SAVE10');
      await expectLater(
        find.byType(CheckoutPage),
        matchesGoldenFile(goldenFile('04_promo_applied', locale)),
      );
    });

    testWidgets('04 promo code refused, $lang', (tester) async {
      await promo(tester, locale, 'EXPIRED');
      await expectLater(
        find.byType(CheckoutPage),
        matchesGoldenFile(goldenFile('04_promo_refused', locale)),
      );
    });
  }
}
