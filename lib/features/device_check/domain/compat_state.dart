// Whether this phone supports eSIM, for the compat banners on 01, 02 and 03
// (T-1.6).
//
// The MVP has no device-check API (PLAN §6 step 9, API.md §9), so the state is
// always [CompatState.unknown] and the banner asks "Does your phone support
// eSIM? Check". The native check (Post-MVP, `/devices/check`) will override
// [compatStateProvider] with the real answer.

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum CompatStatus { supported, unknown, unsupported }

class CompatState {
  const CompatState({required this.status, this.deviceName});

  /// What the MVP always shows.
  static const CompatState unknown = CompatState(status: CompatStatus.unknown);

  final CompatStatus status;

  /// The phone's model, such as "iPhone 15 Pro", once it's known.
  final String? deviceName;

  @override
  bool operator ==(Object other) =>
      other is CompatState &&
      other.status == status &&
      other.deviceName == deviceName;

  @override
  int get hashCode => Object.hash(status, deviceName);
}

/// This phone's eSIM support. Always [CompatState.unknown] in the MVP.
final compatStateProvider = Provider<CompatState>((ref) => CompatState.unknown);
