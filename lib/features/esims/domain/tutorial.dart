// An install guide from `GET /tutorials` (API.md §3.5): the "خطوات التثبيت"
// row on 11.1.1b and the iPhone / Android tiles on Help (11.6).

import '../../../core/models/json_read.dart';

/// `Tutorial.platform`, and the `platform` query of `GET /tutorials`.
enum TutorialPlatform {
  ios('ios'),
  android('android'),

  /// A guide for every phone. Never sent as a query.
  all('all'),

  /// A value this app doesn't know.
  unknown('');

  const TutorialPlatform(this.wire);

  final String wire;

  /// The platform for [value]; [unknown] when it's missing or new.
  static TutorialPlatform parse(Object? value) {
    for (final platform in values) {
      if (platform != unknown && platform.wire == value) return platform;
    }
    return unknown;
  }

  /// The phone a guide is asked for: [ios] for `ios`, [android] for
  /// anything else (the app ships on these two only; other platforms are
  /// development builds).
  static TutorialPlatform forDevice(String? platform) =>
      platform == ios.wire ? ios : android;

  /// The phone in a route's `?platform=` query, or `null` for any other
  /// value.
  static TutorialPlatform? tryPhone(String? value) => switch (value) {
    'ios' => ios,
    'android' => android,
    _ => null,
  };
}

/// `Tutorial.stage`, and the `stage` query of `GET /tutorials`.
enum TutorialStage {
  prePurchase('pre_purchase'),
  install('install'),
  onArrival('on_arrival'),
  troubleshooting('troubleshooting'),

  /// A value this app doesn't know.
  unknown('');

  const TutorialStage(this.wire);

  final String wire;

  /// The stage for [value]; [unknown] when it's missing or new.
  static TutorialStage parse(Object? value) {
    for (final stage in values) {
      if (stage != unknown && stage.wire == value) return stage;
    }
    return unknown;
  }
}

/// A phone brand with its own Android guides: `Tutorial.brand` and the
/// `brands` of `GET /tutorials`. `name` is in the app's language.
class DeviceBrand {
  const DeviceBrand({required this.slug, required this.name});

  /// Parses a brand. Throws [FormatException] when `slug` or `name` is
  /// missing.
  factory DeviceBrand.fromJson(Map<String, dynamic> json) {
    final slug = readNonEmptyString(readString(json['slug'])?.trim());
    final name = readNonEmptyString(readString(json['name'])?.trim());
    if (slug == null || name == null) {
      throw FormatException('Invalid device brand: $json');
    }
    return DeviceBrand(slug: slug, name: name);
  }

  /// The `brand` query value, for example `samsung`.
  final String slug;
  final String name;

  /// The `brand` query rule (API.md §3.5): lower-case letters, digits and
  /// dashes, at most 100 characters.
  static final RegExp _slugRule = RegExp(r'^[a-z0-9-]{1,100}$');

  /// Makers whose `Build.MANUFACTURER` isn't their brand slug.
  static const Map<String, String> manufacturerAliases = {
    'lge': 'lg',
    'hmd global': 'nokia',
    'redmi': 'xiaomi',
    'poco': 'xiaomi',
  };

  /// The brand slug a phone made by [manufacturer] (`Build.MANUFACTURER`,
  /// any case) most likely has: [manufacturerAliases], or the manufacturer
  /// in lower case. `null` when there's none, or it can't be a slug.
  static String? slugForManufacturer(String? manufacturer) {
    final key = manufacturer?.trim().toLowerCase() ?? '';
    final slug = manufacturerAliases[key] ?? key;
    return _slugRule.hasMatch(slug) ? slug : null;
  }

  /// The brand in [brands] whose slug is [slug] (any case), or `null`.
  static DeviceBrand? find(List<DeviceBrand> brands, String? slug) {
    if (slug == null) return null;
    final wanted = slug.toLowerCase();
    for (final brand in brands) {
      if (brand.slug.toLowerCase() == wanted) return brand;
    }
    return null;
  }
}

/// One guide. `title` and `body` are already in the app's language
/// (`Accept-Language`); `body` is Markdown.
class Tutorial {
  const Tutorial({
    required this.id,
    required this.slug,
    required this.title,
    required this.platform,
    required this.stage,
    required this.body,
    this.youtubeId,
    this.brand,
  });

  /// Parses a `Tutorial`. Throws [FormatException] when `id` or `title` is
  /// missing; a missing `body` is empty.
  factory Tutorial.fromJson(Map<String, dynamic> json) {
    final id = readInt(json['id']);
    final title = readNonEmptyString(readString(json['title'])?.trim());
    if (id == null || title == null) {
      throw FormatException('Invalid tutorial: $json');
    }
    return Tutorial(
      id: id,
      slug: readString(json['slug']) ?? '',
      title: title,
      platform: TutorialPlatform.parse(json['platform']),
      stage: TutorialStage.parse(json['stage']),
      body: readString(json['body']) ?? '',
      youtubeId: readNonEmptyString(readString(json['youtube_id'])?.trim()),
      brand: _brandOf(json['brand']),
    );
  }

  final int id;
  final String slug;
  final String title;
  final TutorialPlatform platform;
  final TutorialStage stage;

  /// Markdown.
  final String body;

  /// The YouTube video id, or `null` when the guide has no video.
  final String? youtubeId;

  /// The brand of a brand guide; `null` for a general one.
  final DeviceBrand? brand;

  /// A brand that isn't a valid [DeviceBrand] is a general guide.
  static DeviceBrand? _brandOf(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    try {
      return DeviceBrand.fromJson(value);
    } on FormatException {
      return null;
    }
  }

  /// The video's page, or `null` without [youtubeId].
  Uri? get youtubeUrl => youtubeId == null
      ? null
      : Uri.https('www.youtube.com', '/watch', {'v': youtubeId});
}

/// `GET /tutorials` `data`: the guides in the server's order (the asked
/// brand's first), and the brands with Android guides.
class TutorialList {
  const TutorialList(this.items, {this.brands = const []});

  /// Rows that aren't valid guides or brands are skipped.
  factory TutorialList.fromJson(Map<String, dynamic> json) => TutorialList(
    readList(json['items'], Tutorial.fromJson),
    brands: readList(json['brands'], DeviceBrand.fromJson),
  );

  final List<Tutorial> items;

  /// The brand picker's brands, in the server's order. Always empty on iOS.
  final List<DeviceBrand> brands;
}
