// Asking for notifications after an order (TASKS T-6.5; decided
// 2026-12-21). No Stitch frame: built from the app sheet and buttons.
//
// On 06, right after `POST /orders` succeeded (not when 06 opens for an
// order from a link or a push), while `features.push_notifications` is
// `true`:
// - already allowed (Android 12 and below, or on in settings): no sheet;
// - otherwise the sheet "بدك نخبرك لما تجهز شريحتك؟":
//   - "آه، خبّروني" shows the system prompt, recorded first, after which
//     neither is shown again;
//   - "مش هلّق" (or closing the sheet) asks again at the next order, on at
//     most two orders in total.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/push/push_permission.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../l10n/app_localizations.dart';

/// Shows the sheet for [orderId] when the rules above say so. Safe to call
/// every time 06 opens: an order this run of the app didn't create (06
/// opened from a link or a push) never asks.
Future<void> askForPushAfterOrder(
  BuildContext context,
  WidgetRef ref,
  int orderId,
) async {
  final enabled = ref.read(remoteAppConfigProvider).features.pushNotifications;
  if (!enabled || ref.read(sessionProvider) is! SessionSignedIn) return;
  if (!ref.read(ownNewOrdersProvider).contains(orderId)) return;
  final permission = ref.read(pushPermissionProvider.notifier);
  await permission.refresh();
  if (!context.mounted ||
      !ref.read(pushPermissionProvider).shouldAsk(orderId)) {
    return;
  }
  final yes = await showAppSheet<bool>(
    context: context,
    showClose: false,
    child: const PushPermissionSheet(),
  );
  if (yes == true) {
    await permission.requestSystemPermission(orderId);
  } else {
    await permission.recordNotNow(orderId);
  }
}

/// The sheet's content. Pops `true` for "آه، خبّروني", `false` for
/// "مش هلّق".
class PushPermissionSheet extends StatelessWidget {
  const PushPermissionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              key: const ValueKey('pushAskIcon'),
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.secondaryContainer.withValues(alpha: 0.25),
              ),
              child: Icon(
                Symbols.notifications_active,
                size: 28,
                color: colors.secondary,
                fill: 1,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            t.pushAskTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineMd.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            t.pushAskBody,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.primary(
            key: const ValueKey('pushAskYes'),
            label: t.pushAskYes,
            expand: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton.text(
            key: const ValueKey('pushAskNotNow'),
            label: t.pushAskNotNow,
            expand: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
