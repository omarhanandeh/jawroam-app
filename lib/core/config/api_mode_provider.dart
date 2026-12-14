// Which API implementation the repositories use.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

/// The API implementation every repository uses.
enum ApiMode {
  /// JSON fixtures from `assets/mock_api/` (T-0.9, T-0.10).
  mock,

  /// The backend at `API_BASE_URL`, through Dio.
  real,
}

/// The single place the mock flag is read.
///
/// Each repository provider picks its implementation from this, for example:
///
/// ```dart
/// final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) {
///   return switch (ref.watch(apiModeProvider)) {
///     ApiMode.mock => MockCatalogueRepository(...),
///     ApiMode.real => DioCatalogueRepository(ref.watch(dioProvider)),
///   };
/// });
/// ```
final apiModeProvider = Provider<ApiMode>((ref) {
  return ref.watch(appConfigProvider).useMockApi ? ApiMode.mock : ApiMode.real;
});
