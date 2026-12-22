// Profile (11) reads `GET /auth/me` (API.md §4.7) for a fresh user, the
// "awaiting payment" count on "My orders" and the bell's unread count.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/auth_result.dart';
import '../../notifications/presentation/unread_count.dart';

/// The signed-in user's order counts, from `/auth/me`. Each read also
/// refreshes the session's cached user. `null` for guests.
///
/// Profile shows the cached user straight away, so a failure here only
/// hides the badge; it never shows an error. It isn't retried on a timer:
/// pull to refresh asks again.
final profileEsimCountsProvider = FutureProvider.autoDispose<EsimCounts?>(
  retry: (_, _) => null,
  (ref) async {
    final token = ref.watch(sessionProvider.select((s) => s.token));
    if (token == null) return null;
    final me = await ref.read(authRepositoryProvider).me();
    final session = ref.read(sessionProvider);
    // Only for the session that asked: a sign-out in between wins.
    if (session.token == token) {
      ref
          .read(unreadNotificationsProvider.notifier)
          .set(me.unreadNotifications);
      await ref.read(sessionProvider.notifier).updateUser(me.user);
    }
    return me.esims;
  },
);
