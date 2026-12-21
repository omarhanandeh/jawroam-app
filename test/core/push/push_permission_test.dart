// T-6.5, T-6.8: when the explanation sheet and the حسابي hint show.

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

    test('unknown permission: no sheet, no hint', () {
      const s = PushPermissionState();
      expect(s.shouldAsk(1), isFalse);
      expect(s.showHint, isFalse);
    });

    test('allowed: no sheet, no hint', () {
      const s = PushPermissionState(allowed: true);
      expect(s.shouldAsk(1), isFalse);
      expect(s.showHint, isFalse);
    });

    test('not allowed, never asked: sheet, no hint', () {
      expect(notAllowed.shouldAsk(1), isTrue);
      expect(notAllowed.showHint, isFalse);
    });

    test('"not now" once: asked again at another order only', () {
      final s = notAllowed.copyWith(notNowCount: 1, lastAskedOrderId: 1);
      expect(s.shouldAsk(1), isFalse);
      expect(s.shouldAsk(2), isTrue);
      expect(s.showHint, isFalse);
    });

    test('"not now" twice: never again, hint', () {
      final s = notAllowed.copyWith(notNowCount: 2, lastAskedOrderId: 2);
      expect(s.shouldAsk(3), isFalse);
      expect(s.doneAsking, isTrue);
      expect(s.showHint, isTrue);
    });

    test('system prompt shown and denied: never again, hint', () {
      final s = notAllowed.copyWith(promptShown: true, lastAskedOrderId: 1);
      expect(s.shouldAsk(2), isFalse);
      expect(s.showHint, isTrue);
    });

    test('prompt shown, then allowed in settings: no hint', () {
      const s = PushPermissionState(allowed: true, promptShown: true);
      expect(s.showHint, isFalse);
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
      expect(c.read(pushPermissionProvider).showHint, isTrue);
    });
  });
}
