// What the stores and the launcher see: the app's name in both languages,
// the INTERNET permission and the portrait lock, on both platforms.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/orientation.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('Android', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');

    test('the launcher label is "Jawroam", "جوروم" in Arabic', () {
      expect(manifest, contains('android:label="@string/app_name"'));
      expect(
        _read('android/app/src/main/res/values/strings.xml'),
        contains('<string name="app_name">Jawroam</string>'),
      );
      expect(
        _read('android/app/src/main/res/values-ar/strings.xml'),
        contains('<string name="app_name">جوروم</string>'),
      );
    });

    test('the main manifest declares INTERNET', () {
      expect(
        manifest,
        contains(
          '<uses-permission android:name="android.permission.INTERNET"/>',
        ),
      );
    });

    test('the activity is portrait', () {
      expect(manifest, contains('android:screenOrientation="portrait"'));
    });
  });

  group('iOS', () {
    final plist = _read('ios/Runner/Info.plist');

    /// The strings of the array under [key].
    List<String> array(String key) {
      final body = RegExp(
        '<key>${RegExp.escape(key)}</key>\\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(plist)!.group(1)!;
      return [
        for (final m in RegExp('<string>(.*?)</string>').allMatches(body))
          m.group(1)!,
      ];
    }

    test('the name under the icon is "Jawroam", "جوروم" in Arabic', () {
      expect(
        plist,
        contains('<key>CFBundleDisplayName</key>\n\t<string>Jawroam</string>'),
      );
      expect(plist, isNot(contains('jawroam_app')));
      expect(
        _read('ios/Runner/en.lproj/InfoPlist.strings'),
        contains('"CFBundleDisplayName" = "Jawroam";'),
      );
      expect(
        _read('ios/Runner/ar.lproj/InfoPlist.strings'),
        contains('"CFBundleDisplayName" = "جوروم";'),
      );
    });

    test('portrait only, on iPhone and iPad', () {
      expect(array('UISupportedInterfaceOrientations'), [
        'UIInterfaceOrientationPortrait',
      ]);
      expect(array('UISupportedInterfaceOrientations~ipad'), [
        'UIInterfaceOrientationPortrait',
        'UIInterfaceOrientationPortraitUpsideDown',
      ]);
      expect(plist, contains('<key>UIRequiresFullScreen</key>\n\t<true/>'));
    });
  });

  test('the app asks the system for portrait', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await lockPortrait();
    final call = calls.singleWhere(
      (c) => c.method == 'SystemChrome.setPreferredOrientations',
    );
    expect(call.arguments, ['DeviceOrientation.portraitUp']);
  });
}
