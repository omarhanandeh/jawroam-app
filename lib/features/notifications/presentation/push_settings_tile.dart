// The Notifications row in حسابي (11), from Stitch `84d0db7f`: a [MenuTile]
// with the `notifications` icon between "تغيير كلمة السر" and the saved
// payment methods (decided 2026-12-22; it replaces the T-6.8 hint). The
// frame's count badge is for a notifications inbox, which isn't built.
//
// Shown while `features.push_notifications` is `true` and the user is
// signed in, with the phone's state as the value: "مطفية" or "شغّالة"
// (nothing until it was read). Off: [PushPermissionNotifier.turnOn], the
// system prompt while it was never shown, otherwise the phone's
// notification settings. On: the phone's settings, to manage them. The
// state is read again on resume, so the value follows the settings.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/push/push_permission.dart';
import '../../../core/push/push_service_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/widgets/menu_tile.dart';
import '../../../l10n/app_localizations.dart';

/// Whether [PushSettingsTile] shows: the flag is on and the user is signed
/// in.
bool watchPushSettingsTile(WidgetRef ref) {
  final enabled = ref.watch(
    remoteAppConfigProvider.select((c) => c.features.pushNotifications),
  );
  final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn));
  return enabled && signedIn;
}

class PushSettingsTile extends ConsumerWidget {
  const PushSettingsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final allowed = ref.watch(pushPermissionProvider.select((s) => s.allowed));
    return MenuTile(
      key: const ValueKey('pushSettingsTile'),
      icon: Symbols.notifications,
      label: t.profileMenuNotifications,
      value: switch (allowed) {
        true => t.pushStateOn,
        false => t.pushStateOff,
        null => null,
      },
      onTap: () => allowed == true
          ? ref.read(pushServiceProvider).openSettings()
          : ref.read(pushPermissionProvider.notifier).turnOn(),
    );
  }
}
