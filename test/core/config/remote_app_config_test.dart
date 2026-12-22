import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/remote_app_config.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fromJson', () {
    test('parses app_config.json', () async {
      final config = await MockFixtures().data(
        'app_config.json',
        RemoteAppConfig.fromJson,
      );
      expect(
        config.minAppVersion,
        const PlatformValues(ios: '1.0.0', android: '1.0.0'),
      );
      expect(config.latestAppVersion.android, '1.0.0');
      expect(config.storeUrls.ios, startsWith('https://apps.apple.com/'));
      expect(
        config.storeUrlFor('android'),
        startsWith('https://play.google.com/'),
      );
      expect(config.features, const FeatureFlags());
      expect(config.links.devicesUrl, 'https://jawroam.com/ar/devices');
      expect(
        config.legal,
        const LegalInfo(
          termsUrl: 'https://jawroam.com/ar/terms',
          privacyUrl: 'https://jawroam.com/ar/privacy',
          termsVersion: '1.0',
          privacyVersion: '1.0',
        ),
      );
      expect(
        config.support,
        const SupportInfo(
          whatsappNumber: '+962790000000',
          whatsappUrl: 'https://wa.me/962790000000',
          email: 'support@jawroam.com',
        ),
      );
    });

    test('reads true flags', () {
      final config = RemoteAppConfig.fromJson({
        'features': {
          'card_payment': true,
          'saved_cards': true,
          'push_notifications': true,
          'notifications_inbox': true,
        },
      });
      expect(config.features.cardPayment, isTrue);
      expect(config.features.savedCards, isTrue);
      expect(config.features.pushNotifications, isTrue);
      expect(config.features.notificationsInbox, isTrue);
    });

    test('missing features → all false', () {
      expect(RemoteAppConfig.fromJson({}).features, const FeatureFlags());
    });

    test('a missing key → false', () {
      final config = RemoteAppConfig.fromJson({
        'features': {'card_payment': true},
      });
      expect(config.features.cardPayment, isTrue);
      expect(config.features.savedCards, isFalse);
      expect(config.features.notificationsInbox, isFalse);
    });

    test('the inbox flag is independent of push', () {
      final config = RemoteAppConfig.fromJson({
        'features': {'push_notifications': false, 'notifications_inbox': true},
      });
      expect(config.features.pushNotifications, isFalse);
      expect(config.features.notificationsInbox, isTrue);
    });

    for (final value in <Object?>[
      'true',
      1,
      'yes',
      null,
      <String, dynamic>{},
    ]) {
      test('non-boolean flag ${value.runtimeType} $value → false', () {
        final config = RemoteAppConfig.fromJson({
          'features': {
            'card_payment': value,
            'saved_cards': value,
            'push_notifications': value,
            'notifications_inbox': value,
          },
        });
        expect(config.features, const FeatureFlags());
      });
    }

    test('features of the wrong type → all false', () {
      expect(
        RemoteAppConfig.fromJson({
          'features': [true],
        }).features,
        const FeatureFlags(),
      );
    });

    test('missing links.devices_url → null', () {
      expect(RemoteAppConfig.fromJson({'links': {}}).links.devicesUrl, isNull);
      expect(RemoteAppConfig.fromJson({}).links.devicesUrl, isNull);
      expect(
        RemoteAppConfig.fromJson({
          'links': {'devices_url': ''},
        }).links.devicesUrl,
        isNull,
      );
      expect(
        RemoteAppConfig.fromJson({
          'links': {'devices_url': 5},
        }).links.devicesUrl,
        isNull,
      );
    });

    test('empty data → defaults', () {
      expect(RemoteAppConfig.fromJson({}), RemoteAppConfig.defaults);
    });

    test('wrongly typed sections never throw', () {
      final config = RemoteAppConfig.fromJson({
        'min_app_version': '2.0.0',
        'latest_app_version': null,
        'store_urls': [1, 2],
        'features': 'on',
        'links': 3,
        'legal': true,
        'support': {'whatsapp_url': 42, 'email': 'help@x.com'},
      });
      expect(config.minAppVersion, const PlatformValues());
      expect(config.storeUrlFor('ios'), isNull);
      expect(config.features, const FeatureFlags());
      expect(config.legal, const LegalInfo());
      expect(config.support, const SupportInfo(email: 'help@x.com'));
    });
  });

  group('isUpdateRequired', () {
    RemoteAppConfig withMin({String? ios, String? android}) =>
        RemoteAppConfig.fromJson({
          'min_app_version': {'ios': ios, 'android': android},
        });

    test('below, equal and above the minimum', () {
      final config = withMin(ios: '1.2.0', android: '2.0.0');
      expect(config.isUpdateRequired('1.1.9', 'ios'), isTrue);
      expect(config.isUpdateRequired('1.2.0', 'ios'), isFalse);
      expect(config.isUpdateRequired('1.10.0', 'ios'), isFalse);
      expect(config.isUpdateRequired('1.9.9', 'android'), isTrue);
      expect(config.isUpdateRequired('2.0.1', 'android'), isFalse);
    });

    test('uses the minimum of the given platform', () {
      final config = withMin(ios: '3.0.0', android: '1.0.0');
      expect(config.isUpdateRequired('2.0.0', 'ios'), isTrue);
      expect(config.isUpdateRequired('2.0.0', 'android'), isFalse);
    });

    test('compares numbers, not strings', () {
      expect(withMin(ios: '1.10.0').isUpdateRequired('1.9.0', 'ios'), isTrue);
      expect(withMin(ios: '1.9.0').isUpdateRequired('1.10.0', 'ios'), isFalse);
    });

    test('short versions and suffixes', () {
      expect(withMin(ios: '1.2').isUpdateRequired('1.2.0', 'ios'), isFalse);
      expect(withMin(ios: '1.2.1').isUpdateRequired('1.2', 'ios'), isTrue);
      expect(withMin(ios: '1.0.0').isUpdateRequired('1.0.0+7', 'ios'), isFalse);
      expect(
        withMin(ios: 'v2.0.0').isUpdateRequired('1.5.0-beta', 'ios'),
        isTrue,
      );
    });

    test(
      'no minimum, an unreadable version or an unknown platform → false',
      () {
        expect(
          RemoteAppConfig.defaults.isUpdateRequired('0.0.1', 'ios'),
          isFalse,
        );
        expect(
          withMin(android: '9.0.0').isUpdateRequired('1.0.0', 'ios'),
          isFalse,
        );
        expect(
          withMin(ios: 'latest').isUpdateRequired('1.0.0', 'ios'),
          isFalse,
        );
        expect(
          withMin(ios: '9.0.0').isUpdateRequired('unknown', 'ios'),
          isFalse,
        );
        expect(withMin(ios: '9.0.0').isUpdateRequired('1.0.0', 'web'), isFalse);
      },
    );
  });

  test('parseVersion', () {
    expect(parseVersion('1.2.3'), [1, 2, 3]);
    expect(parseVersion(' 4 '), [4, 0, 0]);
    expect(parseVersion('1.2.3.4'), isNull);
    expect(parseVersion(''), isNull);
    expect(parseVersion(null), isNull);
  });
}
