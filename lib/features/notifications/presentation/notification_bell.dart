// The notifications bell on the Store header (01a, Stitch `28155919`) and the
// حسابي bar (11): a 40px `surfaceContainer` circle with the 22px
// `notifications` icon, and a red badge with the unread count on its top
// right, as in the RTL frame (a dot there; the count is what the user
// asked for). It opens the inbox (11.7) in the current tab.
//
// It shows only while `features.notifications_inbox` is on and the user is
// signed in ([inboxAvailableProvider]); otherwise it's an empty box.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/bidi.dart';
import '../../../l10n/app_localizations.dart';
import 'unread_count.dart';

class NotificationBell extends ConsumerWidget {
  /// [location] is the inbox route of the tab the bell is in.
  const NotificationBell({super.key, required this.location});

  final String location;

  static const double size = 40;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(inboxAvailableProvider)) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final count = ref.watch(unreadNotificationsProvider) ?? 0;
    void open() => context.push(location);

    return Semantics(
      key: const ValueKey('notificationBell'),
      button: true,
      excludeSemantics: true,
      label: t.notificationsBellLabel(count),
      onTap: open,
      child: SizedBox.square(
        dimension: AppSpacing.minTouchTarget,
        child: Center(
          child: Material(
            color: colors.surfaceContainer,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: open,
              child: SizedBox.square(
                dimension: size,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(
                      child: Icon(
                        Symbols.notifications,
                        size: 22,
                        color: colors.primary,
                      ),
                    ),
                    if (count > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: _CountBadge(count: count),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A red pill with a 2px white ring: at least 18×18, 10/700 white, Western
/// digits, "9+" above 9.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      key: const ValueKey('notificationBellBadge'),
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.error,
        borderRadius: AppRadius.rFull,
        border: Border.all(color: colors.surface, width: 2),
      ),
      child: Text(
        ltrIsolate(count > 9 ? '9+' : '$count'),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
