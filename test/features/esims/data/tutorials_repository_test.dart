import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/esims/data/tutorials_repository.dart';
import 'package:jawroam_app/features/esims/domain/tutorial.dart';

import '../../../core/network/dio_client_test.dart'
    show FakeAdapter, errorBody, testClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tutorial', () {
    test('parses every field, and the YouTube link', () {
      final t = Tutorial.fromJson({
        'id': 5,
        'slug': 'install-ios',
        'title': ' تثبيت ',
        'platform': 'ios',
        'stage': 'install',
        'youtube_id': 'abc123',
        'body': '## x',
      });
      expect(t.id, 5);
      expect(t.title, 'تثبيت');
      expect(t.platform, TutorialPlatform.ios);
      expect(t.stage, TutorialStage.install);
      expect(t.body, '## x');
      expect(t.youtubeUrl.toString(), 'https://www.youtube.com/watch?v=abc123');
    });

    test('unknown enums, no video and a missing body are safe', () {
      final t = Tutorial.fromJson({
        'id': 9,
        'title': 'QR',
        'platform': 'harmony',
        'stage': 'later',
        'youtube_id': '',
        'body': null,
      });
      expect(t.platform, TutorialPlatform.unknown);
      expect(t.stage, TutorialStage.unknown);
      expect(t.youtubeId, isNull);
      expect(t.youtubeUrl, isNull);
      expect(t.body, '');
      expect(TutorialPlatform.parse('all'), TutorialPlatform.all);
      expect(t.brand, isNull);
    });

    test('a brand guide and the brands list', () {
      final list = TutorialList.fromJson({
        'items': [
          {
            'id': 1,
            'title': 'Samsung',
            'brand': {'slug': 'samsung', 'name': 'سامسونج'},
          },
          {'id': 2, 'title': 'general', 'brand': null},
          {
            'id': 3,
            'title': 'broken brand',
            'brand': {'slug': ''},
          },
        ],
        'brands': [
          {'slug': 'samsung', 'name': 'سامسونج'},
          {'slug': 'xiaomi'},
          'junk',
        ],
      });
      expect(list.items.first.brand?.slug, 'samsung');
      expect(list.items.first.brand?.name, 'سامسونج');
      expect(list.items[1].brand, isNull);
      // A brand that isn't valid makes it a general guide.
      expect(list.items[2].brand, isNull);
      expect(list.brands.map((b) => b.slug), ['samsung']);
      expect(TutorialList.fromJson({'items': []}).brands, isEmpty);
    });

    test('a row without id or title is skipped by the list', () {
      final list = TutorialList.fromJson({
        'items': [
          {'id': 1, 'title': 'ok'},
          {'title': 'no id'},
          {'id': 2, 'title': '  '},
          'junk',
        ],
      });
      expect(list.items.map((t) => t.id), [1]);
      expect(TutorialList.fromJson({}).items, isEmpty);
    });

    test('the phone for a device and for a route query', () {
      expect(TutorialPlatform.forDevice('ios'), TutorialPlatform.ios);
      expect(TutorialPlatform.forDevice('android'), TutorialPlatform.android);
      expect(TutorialPlatform.forDevice('linux'), TutorialPlatform.android);
      expect(TutorialPlatform.forDevice(null), TutorialPlatform.android);
      expect(TutorialPlatform.tryPhone('ios'), TutorialPlatform.ios);
      expect(TutorialPlatform.tryPhone('android'), TutorialPlatform.android);
      expect(TutorialPlatform.tryPhone('all'), isNull);
      expect(TutorialPlatform.tryPhone(null), isNull);
    });
  });

  group('DeviceBrand matching', () {
    const brands = [
      DeviceBrand(slug: 'samsung', name: 'Samsung'),
      DeviceBrand(slug: 'honor', name: 'HONOR'),
      DeviceBrand(slug: 'xiaomi', name: 'Xiaomi'),
      DeviceBrand(slug: 'lg', name: 'LG'),
    ];

    test('the manufacturer, in any case, is the slug', () {
      expect(DeviceBrand.slugForManufacturer('samsung'), 'samsung');
      expect(DeviceBrand.slugForManufacturer('HONOR'), 'honor');
      expect(DeviceBrand.slugForManufacturer(' Xiaomi '), 'xiaomi');
    });

    test('aliases for makers whose name isn\'t their brand', () {
      expect(DeviceBrand.slugForManufacturer('LGE'), 'lg');
      expect(DeviceBrand.slugForManufacturer('HMD Global'), 'nokia');
      expect(DeviceBrand.slugForManufacturer('Redmi'), 'xiaomi');
      expect(DeviceBrand.slugForManufacturer('POCO'), 'xiaomi');
    });

    test('no manufacturer, or one that can\'t be a slug', () {
      expect(DeviceBrand.slugForManufacturer(null), isNull);
      expect(DeviceBrand.slugForManufacturer(''), isNull);
      expect(DeviceBrand.slugForManufacturer('Some Maker'), isNull);
      expect(DeviceBrand.slugForManufacturer('x' * 101), isNull);
    });

    test('find matches the slug in any case', () {
      expect(DeviceBrand.find(brands, 'HONOR')?.name, 'HONOR');
      expect(DeviceBrand.find(brands, 'samsung')?.slug, 'samsung');
      expect(DeviceBrand.find(brands, 'google'), isNull);
      expect(DeviceBrand.find(brands, null), isNull);
      expect(DeviceBrand.find(const [], 'samsung'), isNull);
    });
  });

  group('MockTutorialsRepository', () {
    test('answers each platform from its fixture, in order', () async {
      final repo = MockTutorialsRepository(MockFixtures());
      final iosList = await repo.fetch(platform: TutorialPlatform.ios);
      expect(iosList.brands, isEmpty);
      final ios = iosList.items;
      expect(ios.map((t) => t.slug), [
        'install-ios',
        'install-qr-other-device',
      ]);
      expect(ios.first.platform, TutorialPlatform.ios);
      expect(ios.first.youtubeId, isNotNull);
      expect(ios.last.platform, TutorialPlatform.all);
      expect(ios.last.youtubeId, isNull);

      final android = await repo.fetch(platform: TutorialPlatform.android);
      expect(android.items.first.slug, 'install-android');
      expect(android.items.first.title, 'تثبيت الشريحة على Android');
      expect(android.brands.map((b) => b.slug), ['samsung', 'xiaomi', 'honor']);
      expect(android.brands.first.name, 'سامسونج');
    });

    test('a listed brand puts its guide first; others are no brand', () async {
      final repo = MockTutorialsRepository(MockFixtures());
      final samsung = await repo.fetch(
        platform: TutorialPlatform.android,
        brand: 'samsung',
        phoneLanguage: 'en',
      );
      expect(samsung.items.map((t) => t.slug), [
        'install-samsung',
        'install-android',
        'install-qr-other-device',
      ]);
      expect(samsung.items.first.brand?.slug, 'samsung');
      expect(samsung.items.first.body, contains('![شاشة إضافة eSIM](https://'));
      expect(samsung.brands, hasLength(3));

      final unknown = await repo.fetch(
        platform: TutorialPlatform.android,
        brand: 'nokia',
      );
      expect(unknown.items.first.slug, 'install-android');
      // iOS ignores the brand.
      final ios = await repo.fetch(
        platform: TutorialPlatform.ios,
        brand: 'samsung',
      );
      expect(ios.items.first.slug, 'install-ios');
    });

    test('answers in English when the app is in English', () async {
      final repo = MockTutorialsRepository(
        MockFixtures(languageCode: () => 'en'),
      );
      final ios = (await repo.fetch(platform: TutorialPlatform.ios)).items;
      expect(ios.first.title, 'Install your eSIM on iPhone');
      expect(ios.first.body, contains('Settings → Cellular → Add eSIM'));
      final honor = await repo.fetch(
        platform: TutorialPlatform.android,
        brand: 'honor',
      );
      expect(honor.items.first.title, 'Install your eSIM on HONOR');
      expect(honor.brands.last.name, 'HONOR');
    });

    test('other stages have no guides', () async {
      final repo = MockTutorialsRepository(MockFixtures());
      final list = await repo.fetch(
        platform: TutorialPlatform.android,
        stage: TutorialStage.troubleshooting,
      );
      expect(list.items, isEmpty);
      expect(list.brands, isEmpty);
    });
  });

  group('DioTutorialsRepository', () {
    late FakeAdapter adapter;
    late DioTutorialsRepository repo;
    final fixtures = MockFixtures();

    setUp(() {
      adapter = FakeAdapter();
      repo = DioTutorialsRepository(
        createApiDio(
          baseUrl: 'https://api.test/api/v1/mobile',
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => null,
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    test('GET /tutorials sends platform and stage, and parses', () async {
      for (final platform in ['ios', 'android']) {
        adapter.reply(
          200,
          await fixtures.load('tutorials_install_$platform.json'),
        );
        final list = await repo.fetch(
          platform: TutorialPlatform.parse(platform),
        );
        final request = adapter.requests.last;
        expect(request.uri.path, '/api/v1/mobile/tutorials');
        expect(request.queryParameters, {
          'platform': platform,
          'stage': 'install',
        });
        expect(list.items, hasLength(2));
        expect(list.brands, platform == 'ios' ? isEmpty : hasLength(3));
      }

      adapter.reply(
        200,
        await fixtures.load('tutorials_install_android_samsung.json'),
      );
      final samsung = await repo.fetch(
        platform: TutorialPlatform.android,
        brand: 'samsung',
        phoneLanguage: 'en',
      );
      expect(adapter.requests.last.queryParameters, {
        'platform': 'android',
        'stage': 'install',
        'brand': 'samsung',
        'phone_language': 'en',
      });
      expect(samsung.items.first.brand?.slug, 'samsung');

      adapter.reply(200, await fixtures.load('tutorials_install_ios.json'));
      await repo.fetch(
        platform: TutorialPlatform.all,
        stage: TutorialStage.onArrival,
      );
      // `all` isn't a query value: the server then uses X-Platform.
      expect(adapter.requests.last.queryParameters, {'stage': 'on_arrival'});
    });

    test('maps errors to ApiException', () async {
      adapter.reply(503, errorBody('maintenance'));
      await expectLater(
        repo.fetch(platform: TutorialPlatform.ios),
        throwsA(
          isA<ApiException>().having((e) => e.errorCode, 'code', 'maintenance'),
        ),
      );
      adapter.fail(DioExceptionType.connectionError);
      await expectLater(
        repo.fetch(platform: TutorialPlatform.ios),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'code',
            ApiErrorCode.networkError,
          ),
        ),
      );
    });
  });

  test('the provider picks the implementation from the API mode', () {
    final mock = ProviderContainer(
      overrides: [apiModeProvider.overrideWithValue(ApiMode.mock)],
    );
    addTearDown(mock.dispose);
    expect(
      mock.read(tutorialsRepositoryProvider),
      isA<MockTutorialsRepository>(),
    );

    final real = ProviderContainer(
      overrides: [
        apiModeProvider.overrideWithValue(ApiMode.real),
        dioProvider.overrideWithValue(Dio()),
      ],
    );
    addTearDown(real.dispose);
    expect(
      real.read(tutorialsRepositoryProvider),
      isA<DioTutorialsRepository>(),
    );
  });
}
