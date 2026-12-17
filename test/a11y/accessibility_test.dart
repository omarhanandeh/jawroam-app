// T-R.4: the accessibility pass, as a test over every MVP screen in both
// languages at 1× and 1.3× text:
//
// - every tap target is at least 48 × 48 (Android's guideline; it also
//   covers iOS's 44);
// - every tappable node has a label, so icon buttons are announced;
// - nothing overflows at 1.3× (an overflow fails the test);
//
// and, in screen_reader_order_test.dart, the reading order in RTL.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../flows/flow_helpers.dart';
import '../helpers/test_app.dart';

/// Signed-in screens, by route. Order ids are the mock fixtures (each
/// state once).
const signedInRoutes = {
  '01 store': '/store',
  '01.1 all destinations': '/store/destinations?tab=countries',
  '02 country': '/store/country/turkey',
  '03 region': '/store/region/europe',
  '04 checkout': '/checkout?package_id=302&days=15&slug=turkey',
  '06 pending': '/checkout/pending/1201',
  '06a success': '/checkout/success/1203',
  '06 failed': '/checkout/failed/1209',
  '09 device check': '/device-check',
  '10.4 legal': '/legal/terms',
  '11 account': '/account',
  '11.1 esims': '/esims',
  '11.1.1 awaiting payment': '/esims/1201',
  '11.1.1 processing': '/esims/1202',
  '11.1.1b ready': '/esims/1203',
  '11.1.1b preparing': '/esims/1204',
  '11.1.1a active': '/esims/1205',
  '11.1.1a unlimited': '/esims/1206',
  '11.1.1a expired': '/esims/1208',
  '11.1.1 cancelled': '/esims/1209',
  '11.2 edit account': '/account/edit',
  '11.4 change password': '/account/password',
  '11.6 help': '/account/help',
  'install steps': '/install-steps',
};

/// Guest screens.
const guestRoutes = {
  '10 login': '/auth/login',
  '10.1 register': '/auth/register',
  '10.2 forgot password': '/auth/forgot',
  '11 account (guest)': '/account',
  '11.1 esims (guest)': '/esims',
};

const _config = RemoteAppConfig(
  links: AppLinks(devicesUrl: 'https://jawroam.com/ar/devices'),
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// Opens [location] on a phone in [lang] at [scale].
Future<TestApp> openScreen(
  WidgetTester tester,
  String location, {
  required String lang,
  required double scale,
  required bool signedIn,
}) async {
  SharedPreferences.setMockInitialValues({'locale': lang});
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  User? user;
  if (signedIn) user = await fixtureUser(tester);
  final app = await pumpTestApp(
    tester,
    store: user == null ? null : signedInStore(user),
    config: _config,
    settle: false,
  );
  await settle(tester);
  await goTo(app, location);
  return app;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final lang in ['ar', 'en']) {
    for (final scale in [1.0, 1.3]) {
      for (final (routes, signedIn) in [
        (signedInRoutes, true),
        (guestRoutes, false),
      ]) {
        for (final MapEntry(key: name, value: location) in routes.entries) {
          testWidgets('$name, $lang, ${scale}x', (tester) async {
            final semantics = tester.ensureSemantics();
            final app = await openScreen(
              tester,
              location,
              lang: lang,
              scale: scale,
              signedIn: signedIn,
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            // Back to each tab's root, so no page is left polling in a
            // hidden tab when the test ends.
            await goTo(app, '/esims');
            await goTo(app, '/account');
            await leave(app);
            semantics.dispose();
          });
        }
      }
    }
  }
}
