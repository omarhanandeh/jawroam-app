// What crash reports say about the app's state: the language, the screen
// and the signed-in user's internal id. Nothing personal.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../locale/locale_provider.dart';
import '../session/session_provider.dart';
import 'crash_reporter.dart';

/// Keeps the reporter's keys up to date while the app runs. `JawroamApp`
/// watches it. Does nothing when the reporter isn't [CrashReporter.enabled]
/// (mock mode, tests).
///
/// - `locale`: the app's language, for example `ar`.
/// - `route`: the route template of the top screen, for example
///   `/esims/:id`, never the real path, so no ids or query values. Each
///   change is also logged as a breadcrumb.
/// - The user identifier: the internal user id, cleared on sign-out.
///
/// `app_version` and `platform` are set once at start
/// (`startCrashReporting`).
final crashContextProvider = Provider<void>((ref) {
  final reporter = ref.watch(crashReporterProvider);
  if (!reporter.enabled) return;

  ref.listen(
    localeProvider,
    (_, locale) => reporter.setKey('locale', locale.toLanguageTag()),
    fireImmediately: true,
  );
  ref.listen(
    sessionProvider.select((s) => s.user?.id),
    (_, id) => reporter.setUserId(id?.toString()),
    fireImmediately: true,
  );

  final router = ref.watch(routerProvider);
  String? last;
  void onRoute() {
    final String template;
    try {
      template = router.state.fullPath ?? '';
    } on Object {
      return; // No route matched yet.
    }
    final route = template.isEmpty ? '/' : template;
    if (route == last) return;
    last = route;
    reporter.setKey('route', route);
    reporter.log('screen $route');
  }

  router.routerDelegate.addListener(onRoute);
  ref.onDispose(() => router.routerDelegate.removeListener(onRoute));
  onRoute();
});
