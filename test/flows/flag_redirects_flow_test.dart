// T-R.2 flow: the feature flags of GET /app-config (API.md §3.1) decide
// which card and saved-card screens exist. Off (as in app_config.json),
// links to them land on the Store or حسابي and nothing points at them; on,
// they open.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/placeholder_pages.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'flow_helpers.dart';

const _savedCards = 'طرق الدفع المحفوظة';

void main() {
  late User user;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> start(
    WidgetTester tester, {
    AppConfigRepository? config,
    bool signedIn = true,
  }) async {
    usePhoneScreen(tester);
    user = await fixtureUser(tester);
    final app = await pumpTestApp(
      tester,
      store: signedIn ? signedInStore(user) : null,
      configRepository: config ?? MockAppConfigRepository(MockFixtures()),
    );
    await settle(tester);
    return app;
  }

  String? placeholder(WidgetTester tester) {
    final pages = tester.widgetList<PlaceholderPage>(
      find.byType(PlaceholderPage),
    );
    return pages.isEmpty ? null : pages.last.screen;
  }

  testWidgets('flags off (app_config.json): links land on Store or حسابي', (
    tester,
  ) async {
    final app = await start(tester);
    final features = app.container.read(remoteAppConfigProvider).features;
    expect(features.cardPayment, isFalse);
    expect(features.savedCards, isFalse);

    await goTo(app, '/checkout/card/9');
    expect(app.location, '/store');
    await goTo(app, '/checkout/processing/9');
    expect(app.location, '/store');
    await goTo(app, '/account/payment-methods');
    expect(app.location, '/account');
    await goTo(app, '/account/payment-methods/add');
    expect(app.location, '/account');

    // Nothing points at them: no saved-cards row, CliQ is the only method.
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text(_savedCards), findsNothing);
    await goTo(app, '/checkout?package_id=302&days=15&slug=turkey');
    expect(find.byType(CheckoutPage), findsOneWidget);
    expect(find.byType(SelectableOptionCard), findsOneWidget);
    expect(find.text('CliQ'), findsWidgets);

    // /account/orders is always the شرائحي tab.
    await goTo(app, '/account/orders');
    expect(app.location, '/esims');
    await leave(app);
  });

  testWidgets('flags off: a guest link to a card route goes to the Store, '
      'not to login', (tester) async {
    final app = await start(tester, signedIn: false);
    await goTo(app, '/checkout/card/9');
    expect(app.location, '/store');
  });

  testWidgets('flags on: the saved-cards row and the card routes open', (
    tester,
  ) async {
    final app = await start(
      tester,
      config: FixedAppConfigRepository(
        const RemoteAppConfig(
          features: FeatureFlags(cardPayment: true, savedCards: true),
        ),
      ),
    );

    await tapAndSettle(tester, find.text('حسابي'));
    expect(find.text(_savedCards), findsOneWidget);
    await tapAndSettle(tester, find.text(_savedCards));
    expect(top(app), '/account/payment-methods');
    expect(placeholder(tester), '11.5');

    await goTo(app, '/checkout/card/9');
    expect(app.location, '/checkout/card/9');
    expect(placeholder(tester), isNotNull);
    await leave(app);
  });
}
