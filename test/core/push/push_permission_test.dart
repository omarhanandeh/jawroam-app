// T-6.5: when the explanation sheet shows; "turn on" from the حسابي row and
// the order banner (system prompt or settings); dismissed order banners.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/push/push_permission.dart';
import 'package:jawroam_app/core/push/push_service.dart';
import 'package:jawroam_app/core/push/push_service_provider.dart';
import 'package:jawroam_app/core/storage/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PushPermissionState', () {
    const notAllowed = PushPermissionState(allowed: false);

    test('unknown permission: no sheet', () {
      const s = PushPermissionState();
      expect(s.shouldAsk(1), isFalse);
    });

    test('allowed: no sheet', () {
      const s = PushPermissionState(allowed: true);
      expect(s.shouldAsk(1), isFalse);
    });

    test('not allowed, never asked: sheet, and "turn on" prompts', () {
      expect(notAllowed.shouldAsk(1), isTrue);
      expect(notAllowed.canPrompt, isTrue);
    });

    test('"not now" once: asked again at another order only', () {
      final s = notAllowed.copyWith(notNowCount: 1, lastAskedOrderId: 1);
      expect(s.shouldAsk(1), isFalse);
      expect(s.shouldAsk(2), isTrue);
    });

    test('"not now" twice: no sheet, but "turn on" still prompts', () {
      final s = notAllowed.copyWith(notNowCount: 2, lastAskedOrderId: 2);
      expect(s.shouldAsk(3), isFalse);
      expect(s.doneAsking, isTrue);
      expect(s.canPrompt, isTrue);
    });

    test('system prompt shown and denied: no sheet, "turn on" opens the '
        'settings', () {
      final s = notAllowed.copyWith(promptShown: true, lastAskedOrderId: 1);
      expect(s.shouldAsk(2), isFalse);
      expect(s.canPrompt, isFalse);
    });
  });

  group('PushPermissionNotifier', () {
    late MockPushService service;

    Future<ProviderContainer> start([Map<String, Object> prefs = const {}]) {
      SharedPreferences.setMockInitialValues(prefs);
      return SharedPreferences.getInstance().then((p) {
        final c = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(p),
            pushServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(c.dispose);
        return c;
      });
    }

    setUp(() => service = MockPushService());

    test('reads the stored answers', () async {
      final c = await start({
        PushPermissionNotifier.promptShownKey: true,
        PushPermissionNotifier.notNowKey: 1,
        PushPermissionNotifier.lastAskedKey: 1205,
      });
      expect(
        c.read(pushPermissionProvider),
        const PushPermissionState(
          promptShown: true,
          notNowCount: 1,
          lastAskedOrderId: 1205,
        ),
      );
    });

    test('refresh reads the phone', () async {
      final c = await start();
      expect(await c.read(pushPermissionProvider.notifier).refresh(), isFalse);
      service.setAllowed(true);
      expect(await c.read(pushPermissionProvider.notifier).refresh(), isTrue);
      expect(c.read(pushPermissionProvider).allowed, isTrue);
    });

    test('"not now" is counted and stored', () async {
      final c = await start();
      await c.read(pushPermissionProvider.notifier).recordNotNow(1201);
      await c.read(pushPermissionProvider.notifier).recordNotNow(1202);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(PushPermissionNotifier.notNowKey), 2);
      expect(prefs.getInt(PushPermissionNotifier.lastAskedKey), 1202);
      expect(c.read(pushPermissionProvider).doneAsking, isTrue);
    });

    test('the system prompt is recorded, then shown', () async {
      service.grantOnRequest = false;
      final c = await start();
      final allowed = await c
          .read(pushPermissionProvider.notifier)
          .requestSystemPermission(1201);
      expect(allowed, isFalse);
      expect(service.prompts, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PushPermissionNotifier.promptShownKey), isTrue);
      expect(prefs.getInt(PushPermissionNotifier.lastAskedKey), 1201);
      expect(c.read(pushPermissionProvider).canPrompt, isFalse);
    });

    test('"turn on": the system prompt first, then the settings', () async {
      service.grantOnRequest = false;
      final c = await start();
      final notifier = c.read(pushPermissionProvider.notifier);
      await notifier.turnOn();
      expect(service.prompts, 1);
      expect(service.settingsOpened, 0);
      expect(c.read(pushPermissionProvider).allowed, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PushPermissionNotifier.promptShownKey), isTrue);
      // Not tied to an order: 06 may still show the sheet for the next one.
      expect(prefs.getInt(PushPermissionNotifier.lastAskedKey), isNull);

      await notifier.turnOn();
      expect(service.prompts, 1);
      expect(service.settingsOpened, 1);
    });

    test('"turn on" after 06 showed the prompt opens the settings', () async {
      final c = await start({PushPermissionNotifier.promptShownKey: true});
      await c.read(pushPermissionProvider.notifier).turnOn();
      expect(service.prompts, 0);
      expect(service.settingsOpened, 1);
    });

    test('"turn on" granted', () async {
      final c = await start();
      await c.read(pushPermissionProvider.notifier).turnOn();
      expect(c.read(pushPermissionProvider).allowed, isTrue);
    });
  });

  group('PushBannerDismissals', () {
    Future<ProviderContainer> start([Map<String, Object> prefs = const {}]) {
      SharedPreferences.setMockInitialValues(prefs);
      return SharedPreferences.getInstance().then((p) {
        final c = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(p)],
        );
        addTearDown(c.dispose);
        return c;
      });
    }

    test('stored, and read back', () async {
      final c = await start();
      await c.read(pushBannerDismissalsProvider.notifier).dismiss(1202);
      await c.read(pushBannerDismissalsProvider.notifier).dismiss(1202);
      expect(c.read(pushBannerDismissalsProvider), {1202});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(PushBannerDismissals.key), ['1202']);

      final again = await start({
        PushBannerDismissals.key: ['1201', 'junk', '1202'],
      });
      expect(again.read(pushBannerDismissalsProvider), {1201, 1202});
    });

    test('keeps the latest ${PushBannerDismissals.keep}', () async {
      final c = await start({
        PushBannerDismissals.key: [
          for (var i = 1; i <= PushBannerDismissals.keep; i++) '$i',
        ],
      });
      await c.read(pushBannerDismissalsProvider.notifier).dismiss(9999);
      final ids = c.read(pushBannerDismissalsProvider);
      expect(ids, hasLength(PushBannerDismissals.keep));
      expect(ids, contains(9999));
      expect(ids, isNot(contains(1)));
    });
  });
}
