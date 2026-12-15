// A destination: a country, a region or global (API.md §2.2), and the
// `GET /destinations` list (API.md §3.3).

import '../../../core/models/json_read.dart';
import '../../../core/models/money.dart';

/// `Destination.type`.
enum DestinationType {
  country('country'),
  region('region'),
  global('global');

  const DestinationType(this.wire);

  /// The value the API sends, and the `type` query of `GET /destinations`.
  final String wire;

  /// The type for [value]. The server calls every row that isn't a region a
  /// country (API.md §2.2), so a missing or unknown value is [country].
  static DestinationType parse(Object? value) {
    for (final type in values) {
      if (type.wire == value) return type;
    }
    return country;
  }

  /// Regions and global open the region page (03); countries open 02.
  bool get isRegionLike => this != country;
}

/// A row in the destination lists, and the header of 02 and 03.
class Destination {
  const Destination({
    required this.id,
    required this.type,
    required this.code,
    required this.slug,
    required this.name,
    this.nameAlt,
    required this.flagUrl,
    required this.imageUrl,
    required this.countriesCount,
    required this.fromPrice,
    required this.isPopular,
  });

  /// Parses a `Destination`. Throws [FormatException] when `id`, `slug` or
  /// `name` is missing; everything else is optional, and an unknown `type`
  /// counts as a country.
  factory Destination.fromJson(Map<String, dynamic> json) {
    final id = readInt(json['id']);
    final slug = readNonEmptyString(json['slug']);
    final name = readNonEmptyString(json['name']);
    if (id == null || slug == null || name == null) {
      throw FormatException('Invalid destination: $json');
    }
    return Destination(
      id: id,
      type: DestinationType.parse(json['type']),
      code: readString(json['code']) ?? '',
      slug: slug,
      name: name,
      nameAlt: readNonEmptyString(readString(json['name_alt'])?.trim()),
      flagUrl: readNonEmptyString(json['flag_url']),
      imageUrl: readNonEmptyString(json['image_url']),
      countriesCount: readInt(json['countries_count']),
      fromPrice: readMoney(json['from_price']),
      isPopular: readBool(json['is_popular']),
    );
  }

  final int id;
  final DestinationType type;

  /// The ISO code for a country (`TR`), the region code for a region
  /// (`EU-42`).
  final String code;

  /// The English slug, the same in both languages. Used in routes.
  final String slug;

  /// Localised by the API from `Accept-Language`.
  final String name;

  /// The name in the other language (English in Arabic, Arabic in English),
  /// the second line on 01.1. `null` when the API has none.
  final String? nameAlt;

  /// `null` for regions and global.
  final String? flagUrl;
  final String? imageUrl;

  /// For regions and global; `null` for countries.
  final int? countriesCount;

  /// The lowest package price. The API always sends it; `null` only when it
  /// was missing or invalid.
  final Money? fromPrice;
  final bool isPopular;

  @override
  bool operator ==(Object other) =>
      other is Destination &&
      other.id == id &&
      other.type == type &&
      other.code == code &&
      other.slug == slug &&
      other.name == name &&
      other.nameAlt == nameAlt &&
      other.flagUrl == flagUrl &&
      other.imageUrl == imageUrl &&
      other.countriesCount == countriesCount &&
      other.fromPrice == fromPrice &&
      other.isPopular == isPopular;

  @override
  int get hashCode => Object.hash(
    id,
    type,
    code,
    slug,
    name,
    nameAlt,
    flagUrl,
    imageUrl,
    countriesCount,
    fromPrice,
    isPopular,
  );

  @override
  String toString() => 'Destination($id, ${type.wire}, $slug)';
}

/// `data` of `GET /destinations?type=&search=`: `{items, total}`. Not
/// paginated.
class DestinationList {
  const DestinationList({required this.items, required this.total});

  /// Rows that can't be parsed are skipped. A missing `total` is the number
  /// of items.
  factory DestinationList.fromJson(Map<String, dynamic> json) {
    final items = readList(json['items'], Destination.fromJson);
    return DestinationList(
      items: items,
      total: readInt(json['total']) ?? items.length,
    );
  }

  final List<Destination> items;

  /// The count for the "N results" line on 01.1.
  final int total;
}
