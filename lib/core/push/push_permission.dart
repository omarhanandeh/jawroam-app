// Whether notifications are allowed, and what the app has asked so far
// (TASKS T-6.5, T-6.8; decided 2026-12-21).
//
// - The explanation sheet appears on 06, at most on two orders, and never
//   once the system prompt has been shown.
// - "مش هلّق" counts one; the system prompt is recorded before it's shown.
// - حسابي shows the "notifications are off" hint once the app won't ask
//   again and notifications still aren't allowed.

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

  /// Whether حسابي shows the hint (with the flag on and signed in).
  bool get showHint => allowed == false && doneAsking;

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
    state = state.copyWith(promptShown: true, lastAskedOrderId: orderId);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(promptShownKey, true);
    await prefs.setInt(lastAskedKey, orderId);
    final allowed = await ref.read(pushServiceProvider).requestPermission();
    if (ref.mounted) state = state.copyWith(allowed: allowed);
    return allowed;
  }
}

final pushPermissionProvider =
    NotifierProvider<PushPermissionNotifier, PushPermissionState>(
      PushPermissionNotifier.new,
    );
