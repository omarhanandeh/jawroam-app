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

  /// The video's page, or `null` without [youtubeId].
  Uri? get youtubeUrl => youtubeId == null
      ? null
      : Uri.https('www.youtube.com', '/watch', {'v': youtubeId});
}

/// `GET /tutorials` `data`: the guides, in the server's `sort_order`.
class TutorialList {
  const TutorialList(this.items);

  /// Rows that aren't valid guides are skipped.
  factory TutorialList.fromJson(Map<String, dynamic> json) =>
      TutorialList(readList(json['items'], Tutorial.fromJson));

  final List<Tutorial> items;
}
