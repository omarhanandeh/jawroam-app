// The supported-devices catalogue and the check for this phone:
// `GET /devices` (API.md §3.6) and `GET /devices/check` (§3.7), with the
// `Device` object of §2.5.

import '../../../core/models/json_read.dart';
import '../../../core/utils/search_text.dart';

/// `Device.esim`: whether a model supports eSIM.
enum DeviceEsim {
  supported('supported'),
  unsupported('unsupported'),

  /// It depends on where the phone was sold (some versions don't).
  varies('varies');

  const DeviceEsim(this.wire);

  final String wire;

  /// The value for [value], or `null` when it's missing or new.
  static DeviceEsim? tryParse(Object? value) {
    for (final esim in values) {
      if (esim.wire == value) return esim;
    }
    return null;
  }
}

/// A phone in the catalogue (API.md §2.5).
///
/// [name] is the Latin model name in both languages ("Galaxy S23"), while
/// [brandName] and [note] are in the app's language. [searchTerms] holds the
/// English and Arabic names, for the search on the phone.
class CatalogDevice {
  const CatalogDevice({
    required this.id,
    required this.brandId,
    required this.brandName,
    required this.name,
    required this.esim,
    this.searchTerms = const [],
    this.popular = false,
    this.note,
  });

  /// Throws [FormatException] when `id`, `name`, the brand or a known
  /// `esim` is missing.
  factory CatalogDevice.fromJson(Map<String, dynamic> json) {
    final id = readNonEmptyString(readString(json['id'])?.trim());
    final name = readNonEmptyString(readString(json['name'])?.trim());
    final brand = readMap(json['brand']);
    final brandId = readNonEmptyString(readString(brand?['id'])?.trim());
    final brandName = readNonEmptyString(readString(brand?['name'])?.trim());
    final esim = DeviceEsim.tryParse(json['esim']);
    if (id == null ||
        name == null ||
        brandId == null ||
        brandName == null ||
        esim == null) {
      throw FormatException('Invalid device: $json');
    }
    return CatalogDevice(
      id: id,
      brandId: brandId,
      brandName: brandName,
      name: name,
      esim: esim,
      searchTerms: readStringList(json['search_terms']),
      popular: readBool(json['popular']),
      note: readNonEmptyString(readString(json['note'])?.trim()),
    );
  }

  final String id;
  final String brandId;
  final String brandName;
  final String name;
  final DeviceEsim esim;
  final List<String> searchTerms;
  final bool popular;
  final String? note;

  /// The API shape (§2.5), for the copy kept on the phone.
  Map<String, dynamic> toJson() => {
    'id': id,
    'brand': {'id': brandId, 'name': brandName},
    'name': name,
    'search_terms': searchTerms,
    'esim': esim.wire,
    'popular': popular,
    'note': note,
  };

  /// Whether this device matches the search [query] (already folded with
  /// [foldSearchText]): every word of the query is in [name], the brand or
  /// a search term (API.md §2.5).
  bool matches(String query) {
    if (query.isEmpty) return true;
    final haystack = [
      name,
      brandName,
      ...searchTerms,
    ].map(foldSearchText).join(' ');
    final compact = haystack.replaceAll(' ', '');
    final words = query.split(' ').where((w) => w.isNotEmpty);
    return words.every(haystack.contains) ||
        compact.contains(query.replaceAll(' ', ''));
  }
}

/// A brand chip of the catalogue: its `id`, name in the app's language, and
/// how many devices it lists.
class CatalogBrand {
  const CatalogBrand({
    required this.id,
    required this.name,
    this.devicesCount = 0,
  });

  /// Throws [FormatException] when `id` or `name` is missing.
  factory CatalogBrand.fromJson(Map<String, dynamic> json) {
    final id = readNonEmptyString(readString(json['id'])?.trim());
    final name = readNonEmptyString(readString(json['name'])?.trim());
    if (id == null || name == null) {
      throw FormatException('Invalid device brand: $json');
    }
    return CatalogBrand(
      id: id,
      name: name,
      devicesCount: readInt(json['devices_count']) ?? 0,
    );
  }

  final String id;
  final String name;
  final int devicesCount;
}

/// `GET /devices` (API.md §3.6): every listed device, in the server's
/// order (brands by their order, popular devices first within a brand).
class DeviceCatalog {
  const DeviceCatalog({
    this.brands = const [],
    this.items = const [],
    this.dataVersion,
  });

  /// Rows that can't be read are skipped. A brand chip without devices is
  /// left out.
  factory DeviceCatalog.fromJson(Map<String, dynamic> json) {
    final items = readList(json['items'], CatalogDevice.fromJson);
    final listed = {for (final d in items) d.brandId};
    return DeviceCatalog(
      brands: [
        for (final b in readList(json['brands'], CatalogBrand.fromJson))
          if (listed.contains(b.id)) b,
      ],
      items: items,
      dataVersion: readNonEmptyString(readString(json['data_version'])),
    );
  }

  final List<CatalogBrand> brands;
  final List<CatalogDevice> items;

  /// A hash of the server's data; it changes with every admin edit.
  final String? dataVersion;

  /// The device with [id], or `null`.
  CatalogDevice? byId(String? id) {
    if (id == null) return null;
    for (final device in items) {
      if (device.id == id) return device;
    }
    return null;
  }
}

/// `GET /devices/check`'s `status`.
enum DeviceCheckStatus {
  supported('supported'),
  unsupported('unsupported'),
  varies('varies'),

  /// The model code matched no device (or there was none).
  unknown('unknown');

  const DeviceCheckStatus(this.wire);

  final String wire;

  /// The status for [value]; [unknown] when it's missing or new.
  static DeviceCheckStatus parse(Object? value) {
    for (final status in values) {
      if (status.wire == value) return status;
    }
    return unknown;
  }
}

/// `GET /devices/check` (API.md §3.7): this phone's eSIM support.
class DeviceCheckResult {
  const DeviceCheckResult({
    required this.status,
    this.model,
    this.device,
    this.note,
  });

  /// The answer when there's no model to check.
  static const DeviceCheckResult unknown = DeviceCheckResult(
    status: DeviceCheckStatus.unknown,
  );

  /// A device that can't be read makes the result `unknown`, as the app
  /// can't show what matched.
  factory DeviceCheckResult.fromJson(Map<String, dynamic> json) {
    final deviceJson = readMap(json['device']);
    CatalogDevice? device;
    if (deviceJson != null) {
      try {
        device = CatalogDevice.fromJson(deviceJson);
      } on FormatException {
        device = null;
      }
    }
    final status = DeviceCheckStatus.parse(json['status']);
    final model = readNonEmptyString(readString(json['model'])?.trim());
    if (device == null) {
      return DeviceCheckResult(status: DeviceCheckStatus.unknown, model: model);
    }
    return DeviceCheckResult(
      status: status,
      model: model,
      device: device,
      note: readNonEmptyString(readString(json['note'])?.trim()),
    );
  }

  final DeviceCheckStatus status;

  /// The model code that was checked, for example `SM-S918B`.
  final String? model;

  /// The matched device; `null` when [status] is `unknown`.
  final CatalogDevice? device;

  /// The caveat to show with the answer, in the app's language.
  final String? note;

  /// The API shape (§3.7), for the copy kept on the phone.
  Map<String, dynamic> toJson() => {
    'status': status.wire,
    'matched_by': device == null ? null : 'identifier',
    'model': model,
    'device': device?.toJson(),
    'note': note,
  };
}
