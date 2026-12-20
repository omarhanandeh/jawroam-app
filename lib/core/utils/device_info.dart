// The platform, app version and device model sent as `X-Platform`,
// `X-App-Version` and `X-Device-Model` (API.md §1.1).

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../network/interceptors/client_headers_interceptor.dart';

/// The version in `pubspec.yaml` (without the build number). A test fails
/// when the two differ, so bump both together.
const String kPubspecVersion = '1.0.0';

/// The app's own version, fixed at build time: `--dart-define=APP_VERSION`,
/// or [kPubspecVersion] when it isn't given.
///
/// Used when the version can't be read from the platform. It must be the real
/// version: a made-up low one (such as `0.0.0`) would be below
/// `min_app_version`, so every request would get 426 `update_required` and
/// lock the user on the update screen.
const String kBuildAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: kPubspecVersion,
);

/// Reads this device's [ClientInfo]. Call once at startup, before
/// `runApp`, and override `clientInfoProvider` with the result.
///
/// Never throws: an app version that can't be read becomes
/// [kBuildAppVersion], and a device model or manufacturer that can't be read
/// is left out.
///
/// The parameters are for tests; by default they read the plugins.
Future<ClientInfo> loadClientInfo({
  TargetPlatform? platform,
  Future<String> Function()? appVersion,
  Future<String?> Function(TargetPlatform platform)? deviceModel,
  Future<String?> Function(TargetPlatform platform)? manufacturer,
}) async {
  final target = platform ?? defaultTargetPlatform;
  return ClientInfo(
    platform: platformName(target),
    appVersion:
        await _orNull(appVersion ?? _packageVersion) ?? kBuildAppVersion,
    deviceModel: await _orNull(() => (deviceModel ?? _deviceModel)(target)),
    manufacturer: await _orNull(() => (manufacturer ?? _manufacturer)(target)),
  );
}

/// The `X-Platform` value: `ios` or `android`. Other platforms (only used
/// in development) send their own name.
String platformName(TargetPlatform platform) {
  return switch (platform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    final other => other.name,
  };
}

/// [read]'s value, or `null` when it throws or gives an empty string.
Future<String?> _orNull(Future<String?> Function() read) async {
  try {
    final value = (await read())?.trim();
    return value == null || value.isEmpty ? null : value;
  } catch (_) {
    return null;
  }
}

Future<String> _packageVersion() async =>
    (await PackageInfo.fromPlatform()).version;

/// The hardware model: `utsname.machine` on iOS (for example `iPhone15,2`),
/// `Build.MODEL` on Android (for example `SM-S918B`).
Future<String?> _deviceModel(TargetPlatform platform) async {
  if (kIsWeb) return null;
  final plugin = DeviceInfoPlugin();
  return switch (platform) {
    TargetPlatform.iOS => (await plugin.iosInfo).utsname.machine,
    TargetPlatform.android => (await plugin.androidInfo).model,
    _ => null,
  };
}

/// `Build.MANUFACTURER` on Android (for example `samsung` or `HONOR`);
/// `null` elsewhere.
Future<String?> _manufacturer(TargetPlatform platform) async {
  if (kIsWeb || platform != TargetPlatform.android) return null;
  return (await DeviceInfoPlugin().androidInfo).manufacturer;
}
