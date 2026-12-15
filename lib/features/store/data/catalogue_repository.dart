// The catalogue: `GET /home`, `GET /destinations` and
// `GET /destinations/{slug}` (API.md §3.2–3.4).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../packages/domain/destination_details.dart';
import '../domain/destination.dart';
import '../domain/home_data.dart';

/// Reads the public catalogue. Every method throws `ApiException` when the
/// request fails.
abstract class CatalogueRepository {
  /// The Store tab: banners, popular countries and tab counts.
  Future<HomeData> fetchHome();

  /// The destinations of one [type], optionally filtered by [search]
  /// (matched on the server against the name in both languages and the
  /// code). A blank [search] isn't sent.
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  });

  /// Everything for the destination page (02 or 03). Throws 404
  /// `destination_not_found` for an unknown [slug].
  Future<DestinationDetails> fetchDestination(String slug);
}

/// Answers from the fixtures in `assets/mock_api/` (see its README).
class MockCatalogueRepository implements CatalogueRepository {
  MockCatalogueRepository(this._fixtures);

  final MockFixtures _fixtures;

  /// The common error codes a search of `!<error_code>` returns (README,
  /// "Triggering errors"), so every error state of 01.1 can be reached.
  static const Set<String> searchErrorCodes = {
    'server_error',
    'maintenance',
    'update_required',
    'invalid_client',
    'too_many_requests',
    'not_found',
    'unauthenticated',
  };

  static String _listFixture(DestinationType type) =>
      'destinations_${type.wire}.json';

  @override
  Future<HomeData> fetchHome() =>
      _fixtures.data('home.json', HomeData.fromJson);

  @override
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  }) async {
    final query = search?.trim() ?? '';
    if (query.startsWith('!') &&
        searchErrorCodes.contains(query.substring(1))) {
      return _fixtures.fail(query.substring(1));
    }

    final list = await _fixtures.data(
      _listFixture(type),
      DestinationList.fromJson,
    );
    if (query.isEmpty) return list;

    final items = [
      for (final d in list.items)
        if (_matches(d, query.toLowerCase())) d,
    ];
    return DestinationList(items: items, total: items.length);
  }

  /// The server matches `name`, `name_ar` and `code`. The fixtures hold only
  /// the Arabic name, so the English slug stands in for the English name.
  static bool _matches(Destination d, String query) =>
      d.name.toLowerCase().contains(query) ||
      d.code.toLowerCase().contains(query) ||
      d.slug.replaceAll('-', ' ').contains(query) ||
      d.slug.contains(query);

  @override
  Future<DestinationDetails> fetchDestination(String slug) async {
    final destination = await _find(slug);
    if (destination == null) return _fixtures.fail('destination_not_found');

    // One page fixture per kind; its header becomes the requested
    // destination, so every slug shows its own name, flag and price.
    final page = destination.type == DestinationType.country
        ? 'destination_country.json'
        : 'destination_region.json';
    final details = await _fixtures.data(page, DestinationDetails.fromJson);
    return DestinationDetails(
      destination: destination,
      coveredCountries: details.coveredCountries,
      packages: details.packages,
      coveringRegions: details.coveringRegions,
    );
  }

  /// The destination with [slug] in any `destinations_*.json`, or `null`.
  Future<Destination?> _find(String slug) async {
    for (final type in DestinationType.values) {
      final body = await _fixtures.load(_listFixture(type));
      final list = ApiResponse.parse(body, DestinationList.fromJson).data;
      for (final d in list.items) {
        if (d.slug == slug) return d;
      }
    }
    return null;
  }
}

/// Calls the API.
class DioCatalogueRepository implements CatalogueRepository {
  DioCatalogueRepository(this._dio);

  final Dio _dio;

  @override
  Future<HomeData> fetchHome() => _get('/home', HomeData.fromJson);

  @override
  Future<DestinationList> fetchDestinations(
    DestinationType type, {
    String? search,
  }) {
    final query = search?.trim() ?? '';
    return _get(
      '/destinations',
      DestinationList.fromJson,
      query: {'type': type.wire, if (query.isNotEmpty) 'search': query},
    );
  }

  @override
  Future<DestinationDetails> fetchDestination(String slug) => _get(
    '/destinations/${Uri.encodeComponent(slug)}',
    DestinationDetails.fromJson,
  );

  Future<T> _get<T>(
    String path,
    T Function(Map<String, dynamic> data) parse, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.get<Object?>(path, queryParameters: query);
      return ApiResponse.parse(
        response.data,
        parse,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [CatalogueRepository] for the current [ApiMode].
final catalogueRepositoryProvider = Provider<CatalogueRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockCatalogueRepository(ref.watch(mockFixturesProvider)),
    ApiMode.real => DioCatalogueRepository(ref.watch(dioProvider)),
  };
});
