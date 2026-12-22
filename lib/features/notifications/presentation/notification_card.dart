// One entry of the inbox (11.7, Stitch `ac577a51`): a 12px-radius white card
// with a border and a small shadow, 14px padding; a 40px tinted circle with
// the event's icon; the bold title with the relative time on the end side;
// the body on two lines. Unread: a light cyan tint and an 8px `cyanLight`
// dot in the top end corner.
//
// v1 has no buttons on the cards (the frame's "تثبيت سريع", "شحن الباقة"…):
// the whole card opens the order. The title and body are the server's, as
// they come: `event` only picks the icon, and an event this version doesn't
// know gets the generic bell.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/inbox_notification.dart';

/// The icon and its colours for an event.
class InboxEventStyle {
  const InboxEventStyle(
    this.icon,
    this.color,
    this.background, {
    this.fill = 0,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double fill;

  /// The style for [event]; any other value gets the generic bell.
  static InboxEventStyle of(String event, AppColors c) => switch (event) {
    'esim_ready' => InboxEventStyle(
      Symbols.check_circle,
      c.success,
      c.successSurface,
      fill: 1,
    ),
    'data_low' => InboxEventStyle(
      Symbols.warning,
      c.warning,
      c.warningSurface,
      fill: 1,
    ),
    'payment_reminder' => InboxEventStyle(
      Symbols.schedule,
      c.warning,
      c.warningSurface,
    ),
    'topup_ready' => InboxEventStyle(
      Symbols.data_saver_on,
      c.secondary,
      c.cyanTint,
    ),
    'order_rejected' => InboxEventStyle(
      Symbols.money_off,
      c.error,
      c.errorContainer,
    ),
    'order_failed' => InboxEventStyle(Symbols.error, c.error, c.errorContainer),
    'order_cancelled' => InboxEventStyle(
      Symbols.cancel,
      c.expired,
      c.expiredSurface,
    ),
    _ => InboxEventStyle(Symbols.notifications, c.primary, c.surfaceContainer),
  };
}

class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    required this.time,
    required this.onTap,
  });

  final InboxNotification notification;

  /// The relative time, already formatted.
  final String time;
  final VoidCallback onTap;

  /// Stitch's `secondary-container/15`.
  static const double unreadTint = 0.15;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final unread = notification.isUnread;
    final style = InboxEventStyle.of(notification.event, colors);
    final radius = AppRadius.rLg;

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: [
        notification.title,
        notification.body,
        time,
        if (unread) t.notificationUnreadLabel,
      ].where((s) => s.isNotEmpty).join('. '),
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
        child: Material(
          color: unread
              ? Color.alphaBlend(
                  colors.secondaryContainer.withValues(alpha: unreadTint),
                  colors.surface,
                )
              : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: style.background,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          style.icon,
                          size: 24,
                          fill: style.fill,
                          color: style.color,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.gutter),
                      Expanded(child: _Texts(notification, time, unread)),
                    ],
                  ),
                ),
                if (unread)
                  PositionedDirectional(
                    top: 14,
                    end: 14,
                    child: Container(
                      key: const ValueKey('notificationUnreadDot'),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.cyanLight,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Texts extends StatelessWidget {
  const _Texts(this.notification, this.time, this.unread);

  final InboxNotification notification;
  final String time;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          // Room for the unread dot (Stitch `pl-4`).
          padding: EdgeInsetsDirectional.only(end: unread ? 16 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: AppTextStyles.labelLg.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  time,
                  style: AppTextStyles.labelSm.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (notification.body.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            notification.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        ],
      ],
    );
  }
}
