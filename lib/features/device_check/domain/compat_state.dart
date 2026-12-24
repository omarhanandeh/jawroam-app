// Whether this phone supports eSIM, for the compat banners on 01, 02 and 03
// and the device row at checkout (04, 04a).
//
// It comes from this phone's check (`GET /devices/check`, API.md §3.7;
// [deviceCheckProvider]), run in the background at launch and kept on the
// phone. Until there's an answer, and when the answer is `unknown`, the
// banner asks "Does your phone support eSIM? Check". `varies` (support
// depends on the version) names the phone with a neutral "Check".
// Unsupported is only ever a warning: checkout isn't blocked (PLAN §0 #10).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_check_providers.dart';
import 'device.dart';

enum CompatStatus { supported, varies, unknown, unsupported }

class CompatState {
  const CompatState({required this.status, this.deviceName});

  /// Before the first answer, and when the phone can't be matched.
  static const CompatState unknown = CompatState(status: CompatStatus.unknown);

  /// The banner's state for [result].
  factory CompatState.fromCheck(DeviceCheckResult? result) {
    final name = result?.device?.name;
    return switch (result?.status) {
      DeviceCheckStatus.supported => CompatState(
        status: CompatStatus.supported,
        deviceName: name,
      ),
      DeviceCheckStatus.unsupported => CompatState(
        status: CompatStatus.unsupported,
        deviceName: name,
      ),
      DeviceCheckStatus.varies => CompatState(
        status: CompatStatus.varies,
        deviceName: name,
      ),
      _ => unknown,
    };
  }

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

/// This phone's eSIM support, from the last check.
final compatStateProvider = Provider<CompatState>(
  (ref) => CompatState.fromCheck(ref.watch(deviceCheckProvider).result),
);
