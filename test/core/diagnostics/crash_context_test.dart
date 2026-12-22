import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/diagnostics/crash_reporter.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_crash_reporter.dart';
import '../../helpers/memory_session_store.dart';
import '../../helpers/test_app.dart';

void main() {
  late User user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    user = await MockFixtures().data(
      'auth_me.json',
      (d) => User.fromJson(d['user'] as Map<String, dynamic>),
    );
  });

  testWidgets('reports locale, route template and the internal user id', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': 'ar'});
    final reporter = FakeCrashReporter();
    final app = await pumpTestApp(
      tester,
      store: MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user)),
      overrides: [crashReporterProvider.overrideWithValue(reporter)],
    );

    expect(reporter.keys['locale'], 'ar');
    expect(reporter.userIds.last, '${user.id}');

    await app.go('/store/country/turkey');
    expect(reporter.keys['route'], isNot(contains('turkey')));
    expect(reporter.keys['route'], contains(':'));
    expect(reporter.logs.last, 'screen ${reporter.keys['route']}');

    // Never the phone, name or email, anywhere.
    final sent = [
      ...reporter.keys.values.map((v) => '$v'),
      ...reporter.userIds.map((v) => '$v'),
      ...reporter.logs,
    ].join(' ');
    expect(sent, isNot(contains(user.phone)));
    expect(sent, isNot(contains(user.name)));
    if (user.email != null) expect(sent, isNot(contains(user.email!)));

    await app.container.read(sessionProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(reporter.userIds.last, isNull);
  });
}
