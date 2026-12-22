// The unread count behind the bells on 01a and حسابي and the Unread tab
// label on 11.7: `notifications.unread_count` from `/auth/me` (API.md §4.7),
// kept current by every inbox answer (§5.7–5.9).
//
// - `null` while the inbox flag is off, for a guest, or before the first
//   answer: the bells then show without a badge.
// - Read when the flag is on and a user signs in, again whenever the app
//   comes back to the foreground, and when a push arrives or is tapped
//   (`PushController`).
// - A failed read keeps the last count; it never shows an error.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart';

/// Whether the inbox shows for this user: the flag is on and they're
/// signed in.
final inboxAvailableProvider = Provider<bool>((ref) {
  final enabled = ref.watch(
    remoteAppConfigProvider.select((c) => c.features.notificationsInbox),
  );
  final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn));
  return enabled && signedIn;
});

/// The current time, for the inbox's groups and relative times. Tests
/// override it.
final inboxClockProvider = Provider<DateTime Function()>((ref) => clock.now);

class UnreadNotificationsNotifier extends Notifier<int?> {
  /// The session the current state belongs to.
  String? _token;

  @override
  int? build() {
    final available = ref.watch(inboxAvailableProvider);
    final token = ref.watch(sessionProvider.select((s) => s.token));
    _token = available ? token : null;
    if (_token == null) return null;
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refresh()),
    );
    ref.onDispose(lifecycle.dispose);
    Future.microtask(refresh);
    return null;
  }

  /// Reads the count from `/auth/me`.
  Future<void> refresh() async {
    final token = _token;
    if (token == null) return;
    try {
      final me = await ref.read(authRepositoryProvider).me();
      if (ref.mounted && _token == token) state = me.unreadNotifications;
    } catch (_) {
      // The last count stays.
    }
  }

  /// Sets the count from an inbox answer or another `/auth/me` read.
  void set(int count) {
    if (_token != null) state = count < 0 ? 0 : count;
  }
}

final unreadNotificationsProvider =
    NotifierProvider<UnreadNotificationsNotifier, int?>(
      UnreadNotificationsNotifier.new,
    );
