// Golden images of the Store in Arabic and English, at 390×844, with the
// tab bar: for a guest (01) and signed in (01a). Compared with the Stitch
// frames "المتجر (تصميم مبسط)" `e2adfe87` (01) and `28155919` (01a; its
// notifications bell stays hidden until Notifications ships, Post-MVP).
//
// "01 store scrolled to the bottom" shows the featured regions under the
// popular countries; Stitch has no frame for that section, so it follows
// the layout agreed on 2026-12-20 (the popular list's heading and rows).
//
// Banner images don't load in tests, so the slides show their titles on the
// 01 backgrounds; flags are a plain two-stripe stand-in.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/app_shell.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/memory_session_store.dart';

import '../../../helpers/golden.dart';
import '../../../helpers/test_app.dart';

void main() {
  late RemoteAppConfig config;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
    config = await MockFixtures().data(
      'app_config.json',
      RemoteAppConfig.fromJson,
    );
  });

  for (final locale in goldenLocales) {
    testWidgets('01 store, ${locale.languageCode}', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
      useGoldenPhone(tester);
      await pumpTestApp(tester, config: config);
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01_store', locale)),
      );
    });

    testWidgets('01 store scrolled to the bottom, ${locale.languageCode}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
      useGoldenPhone(tester);
      await pumpTestApp(tester, config: config);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01_store_bottom', locale)),
      );
    });

    testWidgets('01a store signed in, ${locale.languageCode}', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': locale.languageCode});
      useGoldenPhone(tester);
      final user = await MockFixtures().data(
        'auth_me.json',
        (d) => User.fromJson(d['user'] as Map<String, dynamic>),
      );
      final store = MemorySessionStore()
        ..write(StoredSession(token: '7|abc', user: user));
      await pumpTestApp(tester, config: config, store: store);
      await pumpUntilPainted(tester);
      await expectLater(
        find.byType(AppShell),
        matchesGoldenFile(goldenFile('01a_store_signed_in', locale)),
      );
    });
  }
}
