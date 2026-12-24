import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/api_mode_provider.dart';
import 'package:jawroam_app/core/config/app_config.dart';

void main() {
  const url = 'https://api.example.com';

  AppConfig config({String useMockApi = '', String apiBaseUrl = ''}) =>
      AppConfig.fromValues(useMockApi: useMockApi, apiBaseUrl: apiBaseUrl);

  group('useMockApi', () {
    test('true when USE_MOCK_API=true, with or without a URL', () {
      expect(config(useMockApi: 'true').useMockApi, isTrue);
      expect(config(useMockApi: 'true', apiBaseUrl: url).useMockApi, isTrue);
      expect(config(useMockApi: 'TRUE', apiBaseUrl: url).useMockApi, isTrue);
      expect(config(useMockApi: '1', apiBaseUrl: url).useMockApi, isTrue);
    });

    test('true when no API_BASE_URL is given', () {
      expect(config().useMockApi, isTrue);
      expect(config(useMockApi: 'false').useMockApi, isTrue);
      expect(config(apiBaseUrl: '   ').useMockApi, isTrue);
    });

    test('false with a URL and USE_MOCK_API=false or not given', () {
      expect(config(useMockApi: 'false', apiBaseUrl: url).useMockApi, isFalse);
      expect(config(apiBaseUrl: url).useMockApi, isFalse);
    });

    test('an unknown USE_MOCK_API value counts as not given', () {
      expect(config(useMockApi: 'yes', apiBaseUrl: url).useMockApi, isFalse);
      expect(config(useMockApi: 'yes').useMockApi, isTrue);
    });
  });

  group('URLs', () {
    test('apiUrl adds /api/v1/mobile to the origin', () {
      expect(config(apiBaseUrl: url).apiUrl, '$url/api/v1/mobile');
    });

    test('trailing slashes and spaces are removed', () {
      final c = config(apiBaseUrl: ' $url// ');
      expect(c.apiBaseUrl, url);
      expect(c.apiUrl, '$url/api/v1/mobile');
    });

    test('no URL gives null', () {
      expect(config().apiBaseUrl, isNull);
      expect(config().apiUrl, isNull);
    });
  });

  test('fromEnvironment uses the mock when no defines are passed', () {
    // `flutter test` runs without --dart-define values.
    final c = AppConfig.fromEnvironment();
    expect(c.apiBaseUrl, isNull);
    expect(c.useMockApi, isTrue);
  });

  group('apiModeProvider', () {
    ApiMode modeFor(AppConfig c) {
      final container = ProviderContainer(
        overrides: [appConfigProvider.overrideWithValue(c)],
      );
      addTearDown(container.dispose);
      return container.read(apiModeProvider);
    }

    test('mock or real from the config', () {
      expect(modeFor(config()), ApiMode.mock);
      expect(
        modeFor(config(useMockApi: 'true', apiBaseUrl: url)),
        ApiMode.mock,
      );
      expect(modeFor(config(apiBaseUrl: url)), ApiMode.real);
    });

    test('defaults to the build config (mock in tests)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(apiModeProvider), ApiMode.mock);
    });
  });

  group('releaseProblem', () {
    test('refuses the mock API', () {
      expect(config().releaseProblem(allowMockRelease: ''), isNotNull);
      expect(
        config(
          useMockApi: 'true',
          apiBaseUrl: url,
        ).releaseProblem(allowMockRelease: ''),
        contains('USE_MOCK_API=true'),
      );
      expect(
        config().releaseProblem(allowMockRelease: 'false'),
        contains('API_BASE_URL'),
      );
    });

    test('ALLOW_MOCK_RELEASE=true lets the mock API run', () {
      expect(config().releaseProblem(allowMockRelease: 'true'), isNull);
      expect(config().releaseProblem(allowMockRelease: ' TRUE '), isNull);
      expect(config().releaseProblem(allowMockRelease: '1'), isNull);
    });

    test('the real API needs an https URL', () {
      expect(
        config(apiBaseUrl: url).releaseProblem(allowMockRelease: ''),
        isNull,
      );
      for (final bad in [
        'http://api.example.com',
        'api.example.com',
        'https://',
      ]) {
        expect(
          config(apiBaseUrl: bad).releaseProblem(allowMockRelease: ''),
          contains('https'),
          reason: bad,
        );
      }
    });

    test('ALLOW_MOCK_RELEASE does not allow a plain-http real API', () {
      expect(
        config(apiBaseUrl: 'http://api.example.com')
            .releaseProblem(allowMockRelease: 'true'),
        isNotNull,
      );
    });
  });
}
