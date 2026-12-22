// "Turn on notifications" on Order details (11.1.1a/b), decided 2026-12-22.
// No Stitch frame: [CompatBanner]'s cyan strip (radius 8, 20px `accent`
// icon, 12/500 `primary` message, 12/600 `secondary` action with a
// chevron), plus a close button.
//
// Shown while `features.push_notifications` is `true`, notifications are
// off, and the order waits for something we'll push about: a CliQ order
// awaiting its transfer, an order being prepared (`processing`), or a
// `ready` one whose install data isn't available yet. Tapping it does what
// the حسابي Notifications row does ([PushPermissionNotifier.turnOn]); it
// hides itself once they're on (read again on resume). Closing it hides it
// for that order for good ([PushBannerDismissals]).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/push/push_permission.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/domain/order.dart';

/// Whether [order] is waiting for news we'd push: the CliQ transfer, or the
/// eSIM being prepared.
bool orderAwaitsPush(Order order) => switch (order.status) {
  OrderStatus.awaitingPayment => order.paymentMethod == OrderPaymentMethod.cliq,
  OrderStatus.processing => true,
  OrderStatus.ready => !(order.esim?.install.available ?? false),
  _ => false,
};

/// Whether [PushOrderBanner] shows for [order], so a list leaves no gap
/// for it otherwise.
bool watchPushOrderBanner(WidgetRef ref, Order order) {
  final enabled = ref.watch(
    remoteAppConfigProvider.select((c) => c.features.pushNotifications),
  );
  final off =
      ref.watch(pushPermissionProvider.select((s) => s.allowed)) == false;
  final dismissed = ref.watch(
    pushBannerDismissalsProvider.select((ids) => ids.contains(order.id)),
  );
  return enabled && off && !dismissed && orderAwaitsPush(order);
}

class PushOrderBanner extends ConsumerWidget {
  const PushOrderBanner({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!watchPushOrderBanner(ref, order)) return const SizedBox.shrink();

    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    void turnOn() => ref.read(pushPermissionProvider.notifier).turnOn();

    return Material(
      key: const ValueKey('pushOrderBanner'),
      color: colors.cyanTint,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: turnOn,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            12,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(
                Symbols.notifications_active,
                size: 20,
                color: colors.accent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Semantics(
                  button: true,
                  onTap: turnOn,
                  label: '${t.pushBannerMessage}, ${t.pushBannerAction}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.pushBannerMessage,
                            style: AppTextStyles.labelMd.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          t.pushBannerAction,
                          key: const ValueKey('pushOrderBannerAction'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: colors.secondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        // Mirrors itself (`matchTextDirection`).
                        Icon(
                          Symbols.chevron_right,
                          size: 18,
                          color: colors.secondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('pushOrderBannerDismiss'),
                tooltip: t.pushBannerDismiss,
                onPressed: () => ref
                    .read(pushBannerDismissalsProvider.notifier)
                    .dismiss(order.id),
                icon: Icon(Symbols.close, size: 18, color: colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
