import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/device_info.dart';

void main() {
  test('platform names', () {
    expect(platformName(TargetPlatform.iOS), 'ios');
    expect(platformName(TargetPlatform.android), 'android');
  });

  test('reads platform, version and model', () async {
    final info = await loadClientInfo(
      platform: TargetPlatform.iOS,
      appVersion: () async => '1.4.0',
      deviceModel: (platform) async {
        expect(platform, TargetPlatform.iOS);
        return 'iPhone15,2';
      },
    );
    expect(info.platform, 'ios');
    expect(info.appVersion, '1.4.0');
    expect(info.deviceModel, 'iPhone15,2');
  });

  test('reads the manufacturer, and leaves a blank one out', () async {
    final info = await loadClientInfo(
      platform: TargetPlatform.android,
      appVersion: () async => '1.0.0',
      deviceModel: (_) async => 'SM-S918B',
      manufacturer: (platform) async {
        expect(platform, TargetPlatform.android);
        return ' samsung ';
      },
    );
    expect(info.manufacturer, 'samsung');

    final blank = await loadClientInfo(
      platform: TargetPlatform.android,
      appVersion: () async => '1.0.0',
      manufacturer: (_) async => '',
    );
    expect(blank.manufacturer, isNull);
  });

  test('falls back when the plugins fail', () async {
    final info = await loadClientInfo(
      platform: TargetPlatform.android,
      appVersion: () async => throw Exception('no package info'),
      deviceModel: (_) async => throw Exception('no device info'),
      manufacturer: (_) async => throw Exception('no device info'),
    );
    expect(info.platform, 'android');
    expect(info.appVersion, kBuildAppVersion);
    expect(info.deviceModel, isNull);
    expect(info.manufacturer, isNull);
  });

  test('blank values count as missing', () async {
    final info = await loadClientInfo(
      platform: TargetPlatform.android,
      appVersion: () async => '  ',
      deviceModel: (_) async => '',
    );
    expect(info.appVersion, kBuildAppVersion);
    expect(info.deviceModel, isNull);
  });

  group('fallback version', () {
    test('is the build version, never a made-up one', () {
      expect(kBuildAppVersion, isNot('0.0.0'));
      expect(kBuildAppVersion, matches(RegExp(r'^\d+\.\d+\.\d+$')));
    });

    test('defaults to the pubspec version', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(
        r'^version:\s*(\d+\.\d+\.\d+)',
        multiLine: true,
      ).firstMatch(pubspec);
      expect(match, isNotNull, reason: 'no version in pubspec.yaml');
      expect(
        kPubspecVersion,
        match!.group(1),
        reason: 'update kPubspecVersion in device_info.dart',
      );
    });

    test('is used when the platform version is unreadable', () async {
      final info = await loadClientInfo(
        platform: TargetPlatform.iOS,
        appVersion: () async => throw Exception('no package info'),
        deviceModel: (_) async => null,
      );
      expect(info.appVersion, kBuildAppVersion);
    });
  });
}
