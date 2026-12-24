// Whether notifications are allowed, and what the app has asked so far
// (TASKS T-6.5, T-6.8; decided 2026-12-21).
//
// - The explanation sheet appears on 06 for an order the customer has just
//   created ([OwnNewOrders]), at most on two orders, and never once the
//   system prompt has been shown.
// - "مش هلّق" counts one; the system prompt is recorded before it's shown.
// - حسابي always has a Notifications row (with the flag on), and an order
//   that's waiting for its CliQ transfer or being prepared shows a banner
//   while they're off (decided 2026-12-22, replacing the T-6.8 hint). Both
//   call [PushPermissionNotifier.turnOn]: the system prompt while it hasn't
//   been shown, otherwise the phone's notification settings. The state is
//   read again on resume (`PushController`).
// - A banner dismissed for an order never shows again for it
//   ([PushBannerDismissals]).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/prefs.dart';
import 'push_service_provider.dart';

@immutable
class PushPermissionState {
  const PushPermissionState({
    this.allowed,
    this.promptShown = false,
    this.notNowCount = 0,
    this.lastAskedOrderId,
  });

  /// `null` until the phone was asked ([PushPermissionNotifier.refresh]).
  final bool? allowed;

  /// The system prompt was shown (whatever the answer).
  final bool promptShown;

  /// How many times the sheet was answered "مش هلّق" (or closed).
  final int notNowCount;

  /// The order the sheet last appeared for, so 06 opening again for the
  /// same order doesn't ask again.
  final int? lastAskedOrderId;

  /// The sheet appears on at most this many orders.
  static const int maxAsks = 2;

  /// The app will never show the sheet again.
  bool get doneAsking => promptShown || notNowCount >= maxAsks;

  /// Whether 06 for [orderId] shows the sheet (with the flag on).
  bool shouldAsk(int orderId) =>
      allowed == false && !doneAsking && lastAskedOrderId != orderId;

  /// Whether "turn on" can still show the system prompt. Once it was shown
  /// (on 06 or by "turn on"), it opens the phone's settings instead: iOS
  /// never shows it twice, and Android stops after a denial or two.
  bool get canPrompt => !promptShown;

  PushPermissionState copyWith({
    bool? allowed,
    bool? promptShown,
    int? notNowCount,
    int? lastAskedOrderId,
  }) => PushPermissionState(
    allowed: allowed ?? this.allowed,
    promptShown: promptShown ?? this.promptShown,
    notNowCount: notNowCount ?? this.notNowCount,
    lastAskedOrderId: lastAskedOrderId ?? this.lastAskedOrderId,
  );

  @override
  bool operator ==(Object other) =>
      other is PushPermissionState &&
      other.allowed == allowed &&
      other.promptShown == promptShown &&
      other.notNowCount == notNowCount &&
      other.lastAskedOrderId == lastAskedOrderId;

  @override
  int get hashCode =>
      Object.hash(allowed, promptShown, notNowCount, lastAskedOrderId);

  @override
  String toString() =>
      'PushPermissionState(allowed: $allowed, prompt: $promptShown, '
      'notNow: $notNowCount, last: $lastAskedOrderId)';
}

class PushPermissionNotifier extends Notifier<PushPermissionState> {
  static const String promptShownKey = 'push.prompt_shown';
  static const String notNowKey = 'push.not_now_count';
  static const String lastAskedKey = 'push.last_asked_order';

  @override
  PushPermissionState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return PushPermissionState(
      promptShown: prefs.getBool(promptShownKey) ?? false,
      notNowCount: prefs.getInt(notNowKey) ?? 0,
      lastAskedOrderId: prefs.getInt(lastAskedKey),
    );
  }

  /// Reads the phone's permission again (at start-up, on resume, after the
  /// prompt). Returns it.
  Future<bool> refresh() async {
    final allowed = await ref.read(pushServiceProvider).isAllowed();
    if (ref.mounted) state = state.copyWith(allowed: allowed);
    return allowed;
  }

  /// The sheet was answered "مش هلّق" (or closed) for [orderId].
  Future<void> recordNotNow(int orderId) async {
    state = state.copyWith(
      notNowCount: state.notNowCount + 1,
      lastAskedOrderId: orderId,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(notNowKey, state.notNowCount);
    await prefs.setInt(lastAskedKey, orderId);
  }

  /// "آه، خبّروني" for [orderId]: records that the system prompt is shown
  /// (before showing it), shows it, and returns whether notifications are
  /// allowed afterwards.
  Future<bool> requestSystemPermission(int orderId) async {
    state = state.copyWith(lastAskedOrderId: orderId);
    await ref.read(sharedPreferencesProvider).setInt(lastAskedKey, orderId);
    return _prompt();
  }

  /// The Notifications row in حسابي and the order banner, while
  /// notifications are off: the system prompt if it was never shown
  /// ([PushPermissionState.canPrompt]), otherwise the phone's notification
  /// settings, read again when the app resumes.
  Future<void> turnOn() async {
    if (state.canPrompt) {
      await _prompt();
    } else {
      await ref.read(pushServiceProvider).openSettings();
    }
  }

  /// Records that the system prompt is shown (before showing it), shows it,
  /// and returns whether notifications are allowed afterwards.
  Future<bool> _prompt() async {
    state = state.copyWith(promptShown: true);
    await ref.read(sharedPreferencesProvider).setBool(promptShownKey, true);
    final allowed = await ref.read(pushServiceProvider).requestPermission();
    if (ref.mounted) state = state.copyWith(allowed: allowed);
    return allowed;
  }
}

/// The orders this run of the app created at checkout. 06 asks for
/// notifications only for these: it also opens from a link or a push for
/// any order id, which must not use up one of the two asks.
class OwnNewOrders extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  /// Checkout got [orderId] from `POST /orders`.
  void add(int orderId) => state = {...state, orderId};
}

final ownNewOrdersProvider = NotifierProvider<OwnNewOrders, Set<int>>(
  OwnNewOrders.new,
);

/// The orders whose "turn on notifications" banner was dismissed, kept on
/// the phone so it never comes back for them.
class PushBannerDismissals extends Notifier<Set<int>> {
  static const String key = 'push.banner_dismissed_orders';

  /// The most orders remembered; the oldest go first.
  static const int keep = 50;

  @override
  Set<int> build() {
    final saved = ref.read(sharedPreferencesProvider).getStringList(key);
    return {...?saved?.map(int.tryParse).nonNulls};
  }

  Future<void> dismiss(int orderId) async {
    if (state.contains(orderId)) return;
    final ids = [...state, orderId];
    final kept = ids.length > keep ? ids.sublist(ids.length - keep) : ids;
    state = {...kept};
    await ref.read(sharedPreferencesProvider).setStringList(key, [
      for (final id in kept) '$id',
    ]);
  }
}

final pushPermissionProvider =
    NotifierProvider<PushPermissionNotifier, PushPermissionState>(
      PushPermissionNotifier.new,
    );

final pushBannerDismissalsProvider =
    NotifierProvider<PushBannerDismissals, Set<int>>(PushBannerDismissals.new);
