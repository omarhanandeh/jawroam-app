// A devices repository for a phone whose model code is a different version
// of a supported model: the mock catalogue, and a check that answers
// `varies` for the Galaxy S23 (supported in the catalogue), as the server
// does for an S20 sold in the US.

import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';

const variesNote = 'دعم eSIM بهالنسخة بيعتمد على البلد اللي انباع فيه الجهاز.';

/// The mock catalogue, and a check that answers `varies` for the Galaxy
/// S23 (supported in the catalogue).
class VariesDevicesRepository implements DevicesRepository {
  VariesDevicesRepository(this._inner, {this.note = variesNote});

  final MockDevicesRepository _inner;

  /// The check's note.
  final String note;
  int checks = 0;

  @override
  Future<DevicesFetch> fetchDevices({String? etag}) =>
      _inner.fetchDevices(etag: etag);

  @override
  Future<DeviceCheckResult> check({
    required String platform,
    required String model,
    String? manufacturer,
  }) async {
    checks++;
    final catalog = (await _inner.fetchDevices()).catalog!;
    return DeviceCheckResult(
      status: DeviceCheckStatus.varies,
      model: model,
      device: catalog.byId('samsung-galaxy-s23'),
      note: note,
    );
  }
}
