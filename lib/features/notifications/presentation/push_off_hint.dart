// "Notifications are off" in حسابي (TASKS T-6.8; decided 2026-12-21). No
// Stitch frame: the grey row of the WhatsApp support card, with a text
// button.
//
// Shown while `features.push_notifications` is `true`, the user is signed
// in, notifications aren't allowed and the app won't ask again (the system
// prompt was shown, or "مش هلّق" twice). "افتح الإعدادات" opens the system
// notification settings; the permission is read again on resume, which
// hides the hint once they're on.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/push/push_permission.dart';
import '../../../core/push/push_service_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../l10n/app_localizations.dart';

/// Whether [PushOffHint] shows, so a list leaves no gap for it otherwise.
bool watchPushOffHint(WidgetRef ref) {
  final enabled = ref.watch(
    remoteAppConfigProvider.select((c) => c.features.pushNotifications),
  );
  final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn));
  final show = ref.watch(pushPermissionProvider.select((s) => s.showHint));
  return enabled && signedIn && show;
}

class PushOffHint extends ConsumerWidget {
  const PushOffHint({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!watchPushOffHint(ref)) return const SizedBox.shrink();

    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Container(
      key: const ValueKey('pushOffHint'),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadius.rLg,
      ),
      child: Row(
        children: [
          Icon(Symbols.notifications_off, size: 22, color: colors.textMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.pushOffTitle,
                  style: AppTextStyles.labelLg.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  t.pushOffBody,
                  style: AppTextStyles.labelMd.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          AppButton.text(
            key: const ValueKey('pushOffAction'),
            label: t.pushOffAction,
            onPressed: () => ref.read(pushServiceProvider).openSettings(),
          ),
        ],
      ),
    );
  }
}
