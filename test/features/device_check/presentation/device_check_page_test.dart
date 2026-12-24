// The native device check (09) on the mock API: this phone's card, the
// unknown card, popular devices first, search and chips on the phone, the
// result sheets (09.1–09.3), and the copy kept on the phone.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/core/utils/bidi.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/core/widgets/error_view.dart';
import 'package:jawroam_app/core/widgets/whatsapp_fab.dart';
import 'package:jawroam_app/features/device_check/data/devices_cache.dart';
import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';
import 'package:jawroam_app/features/device_check/presentation/device_check_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';

const _config = RemoteAppConfig(
  support: SupportInfo(whatsappUrl: 'https://wa.me/962790000000'),
);

/// An iPhone 15 Pro: the mock answers supported.
const _iphone = ClientInfo(
  platform: 'ios',
  appVersion: '1.0.0',
  deviceModel: 'iPhone16,1',
);

/// Fails every call, as when offline.
class _OfflineRepository implements DevicesRepository {
  @override
  Future<DevicesFetch> fetchDevices({String? etag}) async =>
      throw const ApiException(errorCode: ApiErrorCode.networkError);

  @override
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  }) async => throw const ApiException(errorCode: ApiErrorCode.networkError);
}

Finder _row(String id) => find.byKey(ValueKey('device-$id'));

/// A `Text` showing [text], ignoring the bidi isolates around Latin names.
Finder _text(String text) => find.byWidgetPredicate(
  (w) => w is Text && stripBidiMarks(w.data ?? '') == text,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<TestApp> open(
    WidgetTester tester, {
    ClientInfo client = testAppClient,
    List overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 2600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final app = await pumpTestApp(
      tester,
      client: client,
      config: _config,
      overrides: overrides.cast(),
    );
    await app.go(AppRoutes.deviceCheck);
    return app;
  }

  testWidgets('a matched phone: its name and badge, its row tagged', (
    tester,
  ) async {
    await open(tester, client: _iphone);
    expect(find.byType(DeviceCheckPage), findsOneWidget);
    final card = find.byKey(const ValueKey('current-device-card'));
    expect(
      find.descendant(of: card, matching: _text('iPhone 15 Pro')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('بيدعم eSIM')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('unknown-device-card')), findsNothing);
    expect(
      find.descendant(
        of: _row('apple-iphone-15-pro'),
        matching: find.text('جهازك'),
      ),
      findsOneWidget,
    );
    expect(find.byType(WhatsAppFab), findsOneWidget);

    // Tapping the card opens its sheet.
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-sheet-supported')),
      findsOneWidget,
    );
  });

  testWidgets('an unmatched phone: the raw model, no badge, the neutral card', (
    tester,
  ) async {
    await open(tester);
    final card = find.byKey(const ValueKey('current-device-card'));
    expect(
      find.descendant(of: card, matching: _text('Pixel 8')),
      findsOneWidget,
    );
    for (final badge in ['بيدعم eSIM', 'ما بيدعم eSIM', 'ليش؟']) {
      expect(
        find.descendant(of: card, matching: find.text(badge)),
        findsNothing,
      );
    }
    expect(find.text('ما قدرنا نتأكد من جهازك'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('find-my-phone')));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byKey(const ValueKey('device-search')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
  });

  testWidgets('under "All": popular devices first, "Show all" opens the '
      'brand', (tester) async {
    await open(tester);
    final apple = find.byKey(const ValueKey('group-apple'));
    expect(
      find.descendant(of: apple, matching: find.text('جهازين شائعين')),
      findsOneWidget,
    );
    expect(_row('apple-iphone-16-pro-max'), findsOneWidget);
    expect(_row('apple-iphone-15-pro'), findsOneWidget);
    expect(_row('apple-iphone-x'), findsNothing, reason: 'not popular');
    // Honor has no popular device: its first ones show, without "Show all".
    expect(_row('honor-x9d'), findsOneWidget);
    expect(find.byKey(const ValueKey('show-all-هونر')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('show-all-أبل')));
    await tester.pumpAndSettle();
    expect(_row('apple-iphone-x'), findsOneWidget);
    expect(_row('samsung-galaxy-s23'), findsNothing);
    expect(find.text('4 أجهزة'), findsOneWidget);

    // "All" brings every brand back.
    await tester.tap(find.byKey(const ValueKey('brand-all')));
    await tester.pumpAndSettle();
    expect(_row('samsung-galaxy-s23'), findsOneWidget);
  });

  testWidgets('search matches Arabic spellings on the phone, and resets', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('device-search')),
      'ايفون ١٣',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_row('apple-iphone-13'), findsOneWidget);
    expect(_row('apple-iphone-15-pro'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('device-search')),
      'nokia 3310',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('ما لقينا هالموديل'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('show-all-devices')));
    await tester.pumpAndSettle();
    expect(find.text('ما لقينا هالموديل'), findsNothing);
    expect(_row('samsung-galaxy-s23'), findsOneWidget);
  });

  testWidgets('after "check another device", the same search filters again', (
    tester,
  ) async {
    await open(tester);
    final search = find.byKey(const ValueKey('device-search'));
    Future<void> type(String query) async {
      await tester.enterText(search, query);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    await type('galaxy a14');
    expect(_row('apple-iphone-15-pro'), findsNothing);
    await tester.tap(_row('samsung-galaxy-a14'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sheet-check-another')));
    await tester.pumpAndSettle();
    // The search is empty and focused, and the whole list is back.
    final field = find.descendant(
      of: search,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).controller.text, isEmpty);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    expect(_row('apple-iphone-15-pro'), findsOneWidget);

    // The same words again filter the list again.
    await type('galaxy a14');
    expect(_row('samsung-galaxy-a14'), findsOneWidget);
    expect(_row('apple-iphone-15-pro'), findsNothing);

    // And after "show all devices" on an empty search.
    await type('nokia 3310');
    await tester.tap(find.byKey(const ValueKey('show-all-devices')));
    await tester.pumpAndSettle();
    await type('nokia 3310');
    expect(find.text('ما لقينا هالموديل'), findsOneWidget);
  });

  testWidgets('each status opens its sheet, with the note', (tester) async {
    final app = await open(tester);

    // 09.2: not supported, then "check another device" focuses the search.
    await tester.tap(find.byKey(const ValueKey('brand-samsung')));
    await tester.pumpAndSettle();
    await tester.tap(_row('samsung-galaxy-a14'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-sheet-unsupported')),
      findsOneWidget,
    );
    expect(_text('Galaxy A14 ما بيدعم eSIM'), findsOneWidget);
    expect(find.byKey(const ValueKey('sheet-whatsapp')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sheet-check-another')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-sheet-unsupported')),
      findsNothing,
    );

    // 09.3: varies, with the numbered tips and the device's note.
    await tester.tap(_row('samsung-galaxy-a35-5g'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('device-sheet-varies')), findsOneWidget);
    expect(
      find.text('دعم eSIM بهالنسخة بيعتمد على البلد اللي انباع فيه الجهاز.'),
      findsOneWidget,
    );
    expect(
      find.text('أو افتح تطبيق جوروم على نفس الجهاز وبنفحصه تلقائياً'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(195, 40)); // the scrim
    await tester.pumpAndSettle();

    // 09.1: supported; "browse packages" goes to the Store.
    await tester.tap(_row('samsung-galaxy-s23'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('device-sheet-supported')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('sheet-browse-packages')));
    await tester.pumpAndSettle();
    expect(app.location, AppRoutes.store);
  });

  testWidgets('the list is kept on the phone; offline it still shows', (
    tester,
  ) async {
    await open(tester);
    final prefs = await SharedPreferences.getInstance();
    final saved = DevicesCache(prefs).readCatalog('ar');
    expect(saved?.catalog.items, hasLength(11));
    expect(saved?.etag, '"${saved?.catalog.dataVersion}"');

    // Next start, offline: the copy shows, with no error.
    await open(
      tester,
      overrides: [
        devicesRepositoryProvider.overrideWithValue(_OfflineRepository()),
      ],
    );
    expect(_row('samsung-galaxy-s23'), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
  });

  testWidgets('a failed pull to refresh keeps the list and says so', (
    tester,
  ) async {
    await open(tester);
    // Next start, offline: the copy shows, and pulling says it's not fresh.
    await open(
      tester,
      overrides: [
        devicesRepositoryProvider.overrideWithValue(_OfflineRepository()),
      ],
    );
    // Far enough for this tall screen: a quarter of it arms the refresh.
    await tester.fling(
      find.byKey(const ValueKey('current-device-card')),
      const Offset(0, 900),
      1000,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('ما قدرنا نحدّث الصفحة، جرّب كمان شوي'), findsOneWidget);
    expect(_row('samsung-galaxy-s23'), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('offline with nothing on the phone: the error and retry', (
    tester,
  ) async {
    await open(
      tester,
      overrides: [
        devicesRepositoryProvider.overrideWithValue(_OfflineRepository()),
      ],
    );
    expect(find.byType(ErrorView), findsOneWidget);
    // This phone's card still shows (it can't be matched).
    expect(find.byKey(const ValueKey('current-device-card')), findsOneWidget);
  });

  testWidgets('the Store banner opens the device check', (tester) async {
    tester.view.physicalSize = const Size(390, 1600) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpTestApp(tester, config: _config);
    await tester.tap(find.byType(CompatBanner));
    await tester.pumpAndSettle();
    // Pushed over the Store, so back returns there.
    expect(find.byType(DeviceCheckPage), findsOneWidget);
  });

  testWidgets('a supported phone turns the Store banner green at launch', (
    tester,
  ) async {
    await pumpTestApp(tester, client: _iphone, config: _config);
    final banner = tester.widget<CompatBanner>(find.byType(CompatBanner));
    expect(banner.variant, CompatBannerVariant.supported);
    expect(banner.deviceName, 'iPhone 15 Pro');
  });
}
