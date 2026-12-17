// Shared steps for the end-to-end flows (T-R.2): the whole app on the mock
// API, driven through the screens as a person would.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:jawroam_app/core/widgets/app_button.dart';

import '../helpers/memory_session_store.dart';
import '../helpers/test_app.dart';

/// A phone-sized screen, tall enough that most pages fit without scrolling.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Lets the mock API answer and the screens update.
///
/// The mock reads its fixtures from the asset bundle, which needs a little
/// real time; loaders and polls never let `pumpAndSettle` finish, so this
/// pumps a fixed time instead.
Future<void> settle(
  WidgetTester tester, {
  Duration time = const Duration(milliseconds: 800),
}) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < time; t += step) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(step);
  }
}

/// Taps [finder] (scrolling it into view first) and settles.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// The [AppButton] labelled [label].
Finder button(String label) => find.widgetWithText(AppButton, label);

/// The location on top, including a route opened with `push`.
String top(TestApp app) {
  final config = app.router.routerDelegate.currentConfiguration;
  final last = config.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.toString()
      : config.uri.toString();
}

/// The user of `auth_me.json`.
Future<User> fixtureUser(WidgetTester tester) async {
  rootBundle.clear();
  return (await tester.runAsync(
    () => MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    ),
  ))!;
}

/// A store that already holds a session for [user].
MemorySessionStore signedInStore(User user, {String token = '7|abc'}) =>
    MemorySessionStore()..write(StoredSession(token: token, user: user));

/// Leaves for the Store and lets the page timers stop, so no poll is
/// pending when the test ends.
Future<void> leave(TestApp app) async {
  app.router.go('/store');
  await settle(app.tester, time: const Duration(seconds: 1));
}

/// Goes to [location] and settles (`TestApp.go` waits for `pumpAndSettle`,
/// which a loader or a poll never lets finish).
Future<void> goTo(TestApp app, String location) async {
  app.router.go(location);
  await settle(app.tester);
}
