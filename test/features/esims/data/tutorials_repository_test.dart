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

  group('MockTutorialsRepository', () {
    test('answers each platform from its fixture, in order', () async {
      final repo = MockTutorialsRepository(MockFixtures());
      final ios = await repo.fetch(platform: TutorialPlatform.ios);
      expect(ios.map((t) => t.slug), [
        'install-ios',
        'install-qr-other-device',
      ]);
      expect(ios.first.platform, TutorialPlatform.ios);
      expect(ios.first.youtubeId, isNotNull);
      expect(ios.last.platform, TutorialPlatform.all);
      expect(ios.last.youtubeId, isNull);

      final android = await repo.fetch(platform: TutorialPlatform.android);
      expect(android.first.slug, 'install-android');
      expect(android.first.title, 'تثبيت الشريحة على Android');
    });

    test('answers in English when the app is in English', () async {
      final repo = MockTutorialsRepository(
        MockFixtures(languageCode: () => 'en'),
      );
      final ios = await repo.fetch(platform: TutorialPlatform.ios);
      expect(ios.first.title, 'Install your eSIM on iPhone');
      expect(ios.first.body, contains('Settings → Cellular → Add eSIM'));
    });

    test('other stages have no guides', () async {
      final repo = MockTutorialsRepository(MockFixtures());
      expect(
        await repo.fetch(
          platform: TutorialPlatform.ios,
          stage: TutorialStage.troubleshooting,
        ),
        isEmpty,
      );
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
        final items = await repo.fetch(
          platform: TutorialPlatform.parse(platform),
        );
        final request = adapter.requests.last;
        expect(request.uri.path, '/api/v1/mobile/tutorials');
        expect(request.queryParameters, {
          'platform': platform,
          'stage': 'install',
        });
        expect(items, hasLength(2));
      }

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
