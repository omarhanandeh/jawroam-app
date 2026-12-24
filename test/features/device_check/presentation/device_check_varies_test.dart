// The device check (09) for a phone whose model code is a different version
// of a supported model (an S20 sold in the US: the device says supported,
// the check says varies). Its card has no badge but "ليش؟", which opens the
// 09.3 sheet with the explanation and the `*#06#` tip; and, in debug builds,
// a long press on the card checks again past the once-a-day copy.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/features/device_check/data/device_check_providers.dart';
import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';
import '../../../helpers/varies_devices_repository.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

const _phone = ClientInfo(
  platform: 'android',
  appVersion: '1.0.0',
  deviceModel: 'SM-S911U',
);

Finder _text(String text) => find.byWidgetPredicate(
  (w) => w is Text && stripBidiMarks(w.data ?? '') == text,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<VariesDevicesRepository> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 2600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    late VariesDevicesRepository repo;
    final app = await pumpTestApp(
      tester,
      client: _phone,
      config: _config,
      overrides: [
        devicesRepositoryProvider.overrideWith(
          (ref) => repo = VariesDevicesRepository(
            MockDevicesRepository(ref.watch(mockFixturesProvider)),
          ),
        ),
      ],
    );
    await app.go(AppRoutes.deviceCheck);
    await tester.pumpAndSettle();
    return repo;
  }

  final card = find.byKey(const ValueKey('current-device-card'));

  testWidgets('the card: the name, no badge, and "ليش؟"', (tester) async {
    await open(tester);
    expect(
      find.descendant(of: card, matching: _text('Galaxy S23')),
      findsOneWidget,
    );
    for (final badge in ['بيدعم eSIM', 'ما بيدعم eSIM', 'حسب النسخة']) {
      expect(
        find.descendant(of: card, matching: find.text(badge)),
        findsNothing,
      );
    }
    expect(find.text('ليش؟'), findsOneWidget);
  });

  testWidgets('"ليش؟" opens 09.3 with the note and the *#06# tip only', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('ليش؟'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('device-sheet-varies')), findsOneWidget);
    expect(find.text(variesNote), findsOneWidget);
    expect(find.textContaining('*#06#', findRichText: true), findsWidgets);
    // The app is already open on this phone.
    expect(
      find.text('أو افتح تطبيق جوروم على نفس الجهاز وبنفحصه تلقائياً'),
      findsNothing,
    );
  });

  testWidgets('the card follows the check; the catalogue row the device', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('device-sheet-varies')), findsOneWidget);
    await tester.tapAt(const Offset(195, 40)); // the scrim
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('device-samsung-galaxy-s23')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-sheet-supported')),
      findsOneWidget,
    );
  });

  testWidgets('debug: a long press on the card checks again now', (
    tester,
  ) async {
    final repo = await open(tester);
    final before = repo.checks;
    // Within the day the copy on the phone is current: no new check.
    await tester.runAsync(
      () =>
          ProviderScope.containerOf(tester.element(card))
              .read(deviceCheckProvider.notifier)
              .checkIfStale(),
    );
    expect(repo.checks, before);

    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(repo.checks, before + 1);
    expect(find.text('Re-checked: varies'), findsOneWidget);
  });
}
