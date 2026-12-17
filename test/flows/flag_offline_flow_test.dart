// T-R.6: the card and saved-card screens stay out of reach whenever the
// app has no flags turned on: with both flags false in /app-config, and
// when /app-config can't be read at all (offline, a 500, maintenance) on a
// fresh start. The app then uses RemoteAppConfig.defaults, both flags off.
//
// Runs the real Dio repositories against the API.md fixtures, so the
// config really fails the way it would on a phone. Manual steps for a
// device are in docs/QA.md.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/widgets/selectable_option_card.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/checkout/presentation/checkout_page.dart';
import 'package:jawroam_app/features/splash/data/app_config_repository.dart';
import 'package:jawroam_app/features/splash/presentation/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import '../mock_api/fixture_files.dart';
import 'fixture_server.dart';
import 'flow_helpers.dart';

const _savedCards = 'طرق الدفع المحفوظة';

/// How /app-config answers, by case name.
const _configAnswers = {
  'both flags false': 'app_config.json',
  'unreachable (offline)': offline,
  'a 500': 'errors/server_error',
  'maintenance (503)': 'errors/maintenance',
};

/// checkout_options.json with a card method added, as a server that
/// ignored its own flag might send it.
Map<String, dynamic> _optionsWithCard() {
  final body = readFixture('checkout_options.json') as Map<String, dynamic>;
  final data = body['data'] as Map<String, dynamic>;
  final cliq = (data['methods'] as List).single as Map<String, dynamic>;
  data['methods'] = [
    cliq,
    {...cliq, 'method': 'card', 'payment_discount_percent': 0},
  ];
  return body;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(TestApp, FixtureServer)> start(
    WidgetTester tester,
    String configAnswer,
  ) async {
    usePhoneScreen(tester);
    final user = await fixtureUser(tester);
    final server = FixtureServer(
      {
        'GET /app-config': configAnswer,
        'GET /auth/me': 'auth_me.json',
        'GET /home': 'home.json',
        'GET /esims': 'esims_list.json',
      },
      bodies: {'GET /checkout/options': _optionsWithCard()},
    );
    final app = await pumpTestApp(
      tester,
      store: signedInStore(user),
      configRepository: DioAppConfigRepository(server.standaloneDio()),
      overrides: server.overrides,
      settle: false,
    );
    await settle(tester);
    return (app, server);
  }

  for (final MapEntry(key: name, value: answer) in _configAnswers.entries) {
    testWidgets('/app-config $name: no card UI, card routes redirect', (
      tester,
    ) async {
      final (app, server) = await start(tester, answer);

      // Splash doesn't hang on the config: the Store opens.
      expect(server.requests.first, 'GET /app-config');
      expect(find.byType(SplashScreen), findsNothing);
      expect(app.location, '/store');
      final features = app.container.read(remoteAppConfigProvider).features;
      expect(features.cardPayment, isFalse);
      expect(features.savedCards, isFalse);

      // Opened directly, the card and saved-card routes go away.
      const redirects = {
        '/checkout/card/9': '/store',
        '/checkout/processing/9': '/store',
        '/account/payment-methods': '/account',
        '/account/payment-methods/add': '/account',
      };
      for (final MapEntry(key: from, value: to) in redirects.entries) {
        await goTo(app, from);
        expect(app.location, to, reason: from);
      }

      // حسابي: no payment-methods row.
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.text(_savedCards), findsNothing);

      // Checkout: CliQ only, even though the options list a card method.
      await goTo(app, '/checkout?package_id=302&days=15&slug=turkey');
      expect(server.requests, contains('GET /checkout/options'));
      expect(find.byType(CheckoutPage), findsOneWidget);
      expect(find.byType(SelectableOptionCard), findsOneWidget);
      expect(find.text('CliQ'), findsWidgets);
      expect(find.textContaining('بطاقة'), findsNothing);
      await leave(app);
    });
  }

  testWidgets('a failed reload keeps the flags already loaded', (tester) async {
    final repository = _Sequence([
      const RemoteAppConfig(
        features: FeatureFlags(cardPayment: true, savedCards: true),
      ),
    ]);
    usePhoneScreen(tester);
    final app = await pumpTestApp(tester, configRepository: repository);
    expect(
      app.container.read(remoteAppConfigProvider).features.savedCards,
      isTrue,
    );
    // Offline from now on; switching the language reloads the config.
    repository.offline = true;
    await app.container.read(remoteAppConfigProvider.notifier).load();
    expect(
      app.container.read(remoteAppConfigProvider).features.savedCards,
      isTrue,
    );
  });
}

/// Answers [answers] in turn, then fails while [offline].
class _Sequence implements AppConfigRepository {
  _Sequence(this.answers);

  final List<RemoteAppConfig> answers;
  bool offline = false;

  @override
  Future<RemoteAppConfig> fetch() async {
    if (offline) throw Exception('offline');
    return answers.removeAt(0);
  }
}
