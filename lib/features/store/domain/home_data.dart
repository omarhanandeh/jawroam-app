// `data` of `GET /home` (API.md §3.2): banners, popular countries, featured
// regions and the tab counts of the Store tab (01, 01a).

import '../../../core/models/json_read.dart';
import 'destination.dart';

/// `banner.link.type`.
enum BannerLinkType {
  none('none'),
  url('url'),
  country('country'),
  region('region'),
  package('package');

  const BannerLinkType(this.wire);

  final String wire;

  /// The type for [value]. A missing or unknown value is [none], so the
  /// banner shows but does nothing when tapped.
  static BannerLinkType parse(Object? value) {
    for (final type in values) {
      if (type.wire == value) return type;
    }
    return none;
  }
}

/// `link.destination`: the page a country, region or package banner opens.
class BannerDestination {
  const BannerDestination({required this.slug, required this.type});

  /// `null` when [json] isn't an object or has no `slug`.
  static BannerDestination? fromJsonOrNull(Object? json) {
    final map = readMap(json);
    final slug = readNonEmptyString(map?['slug']);
    if (map == null || slug == null) return null;
    return BannerDestination(
      slug: slug,
      type: DestinationType.parse(map['type']),
    );
  }

  final String slug;
  final DestinationType type;
}

/// What tapping a banner does.
class BannerLink {
  const BannerLink({
    required this.type,
    required this.value,
    required this.destination,
  });

  static const BannerLink none = BannerLink(
    type: BannerLinkType.none,
    value: null,
    destination: null,
  );

  factory BannerLink.fromJson(Object? json) {
    final map = readMap(json);
    if (map == null) return none;
    final type = BannerLinkType.parse(map['type']);
    final value = map['value'];
    return BannerLink(
      type: type,
      // `value` is a string in the API; a package id sent as a number is
      // accepted too.
      value: value is num ? '$value' : readNonEmptyString(value),
      destination: BannerDestination.fromJsonOrNull(map['destination']),
    );
  }

  final BannerLinkType type;

  /// The URL for `url`, the slug for `country` / `region`, the package id for
  /// `package`; `null` for `none`.
  final String? value;

  /// The destination page for `country`, `region` and `package` links.
  final BannerDestination? destination;

  /// For a `package` link, the package to preselect on the destination page.
  int? get packageId =>
      type == BannerLinkType.package ? int.tryParse(value ?? '') : null;
}

/// A promo banner on the Store tab.
class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.link,
  });

  /// Throws [FormatException] when `id` or `image_url` is missing: a banner
  /// without an image can't be shown.
  factory HomeBanner.fromJson(Map<String, dynamic> json) {
    final id = readInt(json['id']);
    final imageUrl = readNonEmptyString(json['image_url']);
    if (id == null || imageUrl == null) {
      throw FormatException('Invalid banner: $json');
    }
    return HomeBanner(
      id: id,
      title: readString(json['title']) ?? '',
      imageUrl: imageUrl,
      link: BannerLink.fromJson(json['link']),
    );
  }

  final int id;

  /// Used as the image's semantic label.
  final String title;
  final String imageUrl;
  final BannerLink link;
}

/// `tabs`: how many destinations each Store tab has.
class HomeTabCounts {
  const HomeTabCounts({
    required this.countries,
    required this.regions,
    required this.global,
  });

  /// A missing count is 0.
  factory HomeTabCounts.fromJson(Object? json) {
    final map = readMap(json) ?? const {};
    int count(String key) => readInt(readMap(map[key])?['count']) ?? 0;
    return HomeTabCounts(
      countries: count('countries'),
      regions: count('regions'),
      global: count('global'),
    );
  }

  final int countries;
  final int regions;
  final int global;

  /// The count for a tab, for "Show all countries (+190)".
  int of(DestinationType type) => switch (type) {
    DestinationType.country => countries,
    DestinationType.region => regions,
    DestinationType.global => global,
  };
}

/// `data` of `GET /home`.
class HomeData {
  const HomeData({
    required this.banners,
    required this.popular,
    this.featuredRegions = const [],
    required this.tabs,
  });

  factory HomeData.fromJson(Map<String, dynamic> json) => HomeData(
    banners: readList(json['banners'], HomeBanner.fromJson),
    popular: readList(json['popular'], Destination.fromJson),
    featuredRegions: readList(json['featured_regions'], _featuredRegionOrNull),
    tabs: HomeTabCounts.fromJson(json['tabs']),
  );

  /// A `featured_regions` entry, or `null` (skipped) when its `type` isn't
  /// `region` or `global`. Only `type` decides: the server types global by
  /// the region row's code (API.md §2.2), so the app never guesses from the
  /// code or the name.
  static Destination? _featuredRegionOrNull(Map<String, dynamic> json) {
    final destination = Destination.fromJson(json);
    return destination.type.isRegionLike ? destination : null;
  }

  final List<HomeBanner> banners;

  /// At most 10 popular countries.
  final List<Destination> popular;

  /// At most 10 featured regions and global destinations, shown under the
  /// popular countries. Empty when the key is missing (older backends).
  final List<Destination> featuredRegions;
  final HomeTabCounts tabs;
}
