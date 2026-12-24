// Build-time configuration, read from `--dart-define` values.
//
//   flutter run                                    # mock API
//   flutter run --dart-define=USE_MOCK_API=false \
//               --dart-define=API_BASE_URL=https://api.example.com
//
// See README.md, "Running the app".

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The API path under [AppConfig.apiBaseUrl] (API.md: `{BASE_URL}/api/v1/mobile`).
const String kApiPath = '/api/v1/mobile';

/// Build-time configuration.
///
/// Read [useMockApi] only through `apiModeProvider`; no other code reads the
/// flag.
class AppConfig {
  /// Builds the config from the raw `--dart-define` strings. An empty string
  /// means the value wasn't given.
  ///
  /// - [apiBaseUrl] is `API_BASE_URL`: the backend's origin, for example
  ///   `https://api.example.com`, without `/api/v1/mobile`. Surrounding spaces
  ///   and trailing slashes are removed.
  /// - [useMockApi] is `true` when `USE_MOCK_API` is `true` (or `1`), or when
  ///   there's no `API_BASE_URL`: without a URL the real API can't be used, so
  ///   `USE_MOCK_API=false` alone still gives the mock. Any other value
  ///   counts as not given.
  factory AppConfig.fromValues({
    required String useMockApi,
    required String apiBaseUrl,
  }) {
    final baseUrl = apiBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final flag = useMockApi.trim().toLowerCase();
    final mockRequested = flag == 'true' || flag == '1';
    return AppConfig._(
      apiBaseUrl: baseUrl.isEmpty ? null : baseUrl,
      useMockApi: mockRequested || baseUrl.isEmpty,
    );
  }

  /// The config of this build, from `--dart-define`.
  factory AppConfig.fromEnvironment() => AppConfig.fromValues(
    useMockApi: const String.fromEnvironment('USE_MOCK_API'),
    apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
  );

  /// `ALLOW_MOCK_RELEASE` of this build: `true` lets a release build run on
  /// the mock API (a demo build). Never for a store build.
  static const String allowMockReleaseValue = String.fromEnvironment(
    'ALLOW_MOCK_RELEASE',
  );

  /// Why a **release** build with this config must not run, or `null` when
  /// it may. `main()` checks it before anything else, so a build made
  /// without the `--dart-define` values can't reach a customer looking like
  /// the real app.
  ///
  /// - The mock API is refused, unless [allowMockRelease] (the raw
  ///   `ALLOW_MOCK_RELEASE` value) is `true` or `1`.
  /// - The real API needs an `https://` `API_BASE_URL` with a host.
  String? releaseProblem({String allowMockRelease = allowMockReleaseValue}) {
    if (useMockApi) {
      final flag = allowMockRelease.trim().toLowerCase();
      if (flag == 'true' || flag == '1') return null;
      return apiBaseUrl == null
          ? 'This release build has no API_BASE_URL, so it would run on the '
                'mock API. Build with --dart-define=USE_MOCK_API=false '
                '--dart-define=API_BASE_URL=https://… (README, "Production '
                'build"), or pass --dart-define=ALLOW_MOCK_RELEASE=true for '
                'a demo build.'
          : 'This release build has USE_MOCK_API=true. Build with '
                '--dart-define=USE_MOCK_API=false, or pass '
                '--dart-define=ALLOW_MOCK_RELEASE=true for a demo build.';
    }
    final uri = Uri.tryParse(apiBaseUrl ?? '');
    if (uri == null || !uri.isScheme('https') || uri.host.isEmpty) {
      return 'This release build\'s API_BASE_URL is not an https:// URL. '
          'Build with --dart-define=API_BASE_URL=https://… (README, '
          '"Production build").';
    }
    return null;
  }

  const AppConfig._({required this.apiBaseUrl, required this.useMockApi});

  /// `API_BASE_URL` without a trailing slash, or `null` when it wasn't given.
  final String? apiBaseUrl;

  /// Whether repositories use the mock implementations (T-0.10).
  final bool useMockApi;

  /// The base URL for Dio: `{API_BASE_URL}/api/v1/mobile`, or `null` when
  /// there's no `API_BASE_URL` (then [useMockApi] is `true`).
  String? get apiUrl => apiBaseUrl == null ? null : '$apiBaseUrl$kApiPath';

  @override
  String toString() =>
      'AppConfig(apiBaseUrl: $apiBaseUrl, useMockApi: $useMockApi)';
}

/// The build's [AppConfig]. Tests override it.
final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
