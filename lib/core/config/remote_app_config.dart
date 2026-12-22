// The server's app configuration from `GET /app-config` (API.md §3.1).
//
// Parsing is tolerant: a missing or wrongly typed value never throws. It
// falls back to the default (`false` for flags, `null` for everything
// else), so an odd response still gives the safe MVP behaviour (PLAN §0.1).

import 'package:flutter/foundation.dart';

/// A value per platform (`ios` / `android`), such as a version or store URL.
@immutable
class PlatformValues {
  const PlatformValues({this.ios, this.android});

  factory PlatformValues.fromJson(Object? json) {
    final map = _map(json);
    return PlatformValues(
      ios: _string(map['ios']),
      android: _string(map['android']),
    );
  }

  final String? ios;
  final String? android;

  /// The value for [platform] (`ios` or `android`, as in `X-Platform`), or
  /// `null` for an unknown platform or a missing value.
  String? forPlatform(String platform) => switch (platform) {
    'ios' => ios,
    'android' => android,
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is PlatformValues && other.ios == ios && other.android == android;

  @override
  int get hashCode => Object.hash(ios, android);
}

/// The backend feature flags (PLAN §0.1). All `false` in the MVP.
@immutable
class FeatureFlags {
  const FeatureFlags({
    this.cardPayment = false,
    this.savedCards = false,
    this.pushNotifications = false,
    this.notificationsInbox = false,
  });

  /// A missing object, a missing key or a non-boolean value is `false`.
  factory FeatureFlags.fromJson(Object? json) {
    final map = _map(json);
    return FeatureFlags(
      cardPayment: map['card_payment'] == true,
      savedCards: map['saved_cards'] == true,
      pushNotifications: map['push_notifications'] == true,
      notificationsInbox: map['notifications_inbox'] == true,
    );
  }

  /// Card payment (04c, 04d).
  final bool cardPayment;

  /// Saved payment methods (11.5, 11.5a, 11.5.1).
  final bool savedCards;

  /// Push notifications (API.md §5.5, §6.6, TASKS Phase 6). While it's
  /// `false` the app doesn't ask for permission, doesn't register a token
  /// and shows no push UI.
  final bool pushNotifications;

  /// The notifications inbox (11.7, API.md §5.7–5.9): the bell on 01a and
  /// حسابي. Independent of [pushNotifications]. While it's `false` the app
  /// shows no bell and no inbox.
  final bool notificationsInbox;

  @override
  bool operator ==(Object other) =>
      other is FeatureFlags &&
      other.cardPayment == cardPayment &&
      other.savedCards == savedCards &&
      other.pushNotifications == pushNotifications &&
      other.notificationsInbox == notificationsInbox;

  @override
  int get hashCode => Object.hash(
    cardPayment,
    savedCards,
    pushNotifications,
    notificationsInbox,
  );
}

/// Website links, in the request's language.
@immutable
class AppLinks {
  const AppLinks({this.devicesUrl});

  factory AppLinks.fromJson(Object? json) =>
      AppLinks(devicesUrl: _string(_map(json)['devices_url']));

  /// The website's device-compatibility page. The app no longer opens it:
  /// Device check (09) is native (API.md §3.6, §3.7). Kept as the server
  /// still sends it for older builds.
  final String? devicesUrl;

  @override
  bool operator ==(Object other) =>
      other is AppLinks && other.devicesUrl == devicesUrl;

  @override
  int get hashCode => devicesUrl.hashCode;
}

/// Terms and privacy pages, in the request's language.
@immutable
class LegalInfo {
  const LegalInfo({
    this.termsUrl,
    this.privacyUrl,
    this.termsVersion,
    this.privacyVersion,
  });

  factory LegalInfo.fromJson(Object? json) {
    final map = _map(json);
    return LegalInfo(
      termsUrl: _string(map['terms_url']),
      privacyUrl: _string(map['privacy_url']),
      termsVersion: _string(map['terms_version']),
      privacyVersion: _string(map['privacy_version']),
    );
  }

  final String? termsUrl;
  final String? privacyUrl;
  final String? termsVersion;
  final String? privacyVersion;

  @override
  bool operator ==(Object other) =>
      other is LegalInfo &&
      other.termsUrl == termsUrl &&
      other.privacyUrl == privacyUrl &&
      other.termsVersion == termsVersion &&
      other.privacyVersion == privacyVersion;

  @override
  int get hashCode =>
      Object.hash(termsUrl, privacyUrl, termsVersion, privacyVersion);
}

/// How to reach support.
@immutable
class SupportInfo {
  const SupportInfo({this.whatsappNumber, this.whatsappUrl, this.email});

  factory SupportInfo.fromJson(Object? json) {
    final map = _map(json);
    return SupportInfo(
      whatsappNumber: _string(map['whatsapp_number']),
      whatsappUrl: _string(map['whatsapp_url']),
      email: _string(map['email']),
    );
  }

  /// E.164, for example `+962790000000`.
  final String? whatsappNumber;

  /// `https://wa.me/{digits}`.
  final String? whatsappUrl;
  final String? email;

  @override
  bool operator ==(Object other) =>
      other is SupportInfo &&
      other.whatsappNumber == whatsappNumber &&
      other.whatsappUrl == whatsappUrl &&
      other.email == email;

  @override
  int get hashCode => Object.hash(whatsappNumber, whatsappUrl, email);
}

/// The parsed `data` of `GET /app-config`.
@immutable
class RemoteAppConfig {
  const RemoteAppConfig({
    this.minAppVersion = const PlatformValues(),
    this.latestAppVersion = const PlatformValues(),
    this.storeUrls = const PlatformValues(),
    this.features = const FeatureFlags(),
    this.links = const AppLinks(),
    this.legal = const LegalInfo(),
    this.support = const SupportInfo(),
  });

  /// What the app uses when `/app-config` hasn't loaded or failed: every
  /// flag `false`, no links, and no minimum version.
  static const RemoteAppConfig defaults = RemoteAppConfig();

  /// Never throws: anything missing or of the wrong type takes its default.
  factory RemoteAppConfig.fromJson(Map<String, dynamic> json) =>
      RemoteAppConfig(
        minAppVersion: PlatformValues.fromJson(json['min_app_version']),
        latestAppVersion: PlatformValues.fromJson(json['latest_app_version']),
        storeUrls: PlatformValues.fromJson(json['store_urls']),
        features: FeatureFlags.fromJson(json['features']),
        links: AppLinks.fromJson(json['links']),
        legal: LegalInfo.fromJson(json['legal']),
        support: SupportInfo.fromJson(json['support']),
      );

  final PlatformValues minAppVersion;
  final PlatformValues latestAppVersion;
  final PlatformValues storeUrls;
  final FeatureFlags features;
  final AppLinks links;
  final LegalInfo legal;
  final SupportInfo support;

  /// Whether [appVersion] is below `min_app_version` for [platform].
  ///
  /// Only the numeric `major.minor.patch` part is compared (missing parts
  /// count as 0; a `-beta` or `+build` suffix is ignored). If either version
  /// can't be read, or there's no minimum for [platform], the app isn't
  /// blocked.
  bool isUpdateRequired(String appVersion, String platform) {
    final min = parseVersion(minAppVersion.forPlatform(platform));
    final current = parseVersion(appVersion);
    if (min == null || current == null) return false;
    return compareVersions(current, min) < 0;
  }

  /// The store page for [platform], or `null`.
  String? storeUrlFor(String platform) => storeUrls.forPlatform(platform);

  @override
  bool operator ==(Object other) =>
      other is RemoteAppConfig &&
      other.minAppVersion == minAppVersion &&
      other.latestAppVersion == latestAppVersion &&
      other.storeUrls == storeUrls &&
      other.features == features &&
      other.links == links &&
      other.legal == legal &&
      other.support == support;

  @override
  int get hashCode => Object.hash(
    minAppVersion,
    latestAppVersion,
    storeUrls,
    features,
    links,
    legal,
    support,
  );
}

/// `[major, minor, patch]` from a version such as `1.2.3`, `1.2`,
/// `v1.2.3-beta` or `1.2.3+45`, or `null` when it can't be read.
@visibleForTesting
List<int>? parseVersion(String? version) {
  if (version == null) return null;
  final match = RegExp(r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:[-+].*)?$')
      .firstMatch(version.trim());
  if (match == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(match.group(i) ?? '0')];
}

/// Negative, zero or positive as [a] is below, equal to or above [b].
@visibleForTesting
int compareVersions(List<int> a, List<int> b) {
  for (var i = 0; i < 3; i++) {
    final diff = a[i].compareTo(b[i]);
    if (diff != 0) return diff;
  }
  return 0;
}

Map<String, dynamic> _map(Object? json) =>
    json is Map ? Map<String, dynamic>.from(json) : const {};

String? _string(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
