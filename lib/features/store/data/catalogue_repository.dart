// The catalogue: `GET /home`, `GET /destinations` and
// `GET /destinations/{slug}` (API.md §3.2–3.4).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/utils/search_text.dart';
import '../../packages/domain/destination_details.dart';
import '../domain/destination.dart';
import '../domain/home_data.dart';

/// Reads the public catalogue. Every method throws `ApiException` when the
/// request fails.
abstract class CatalogueRepository {
  /// The Store tab: banners, popular countries and tab counts.
  Future<HomeData> fetchHome();

  /// The destinations of one [type], optionally filtered by [search]
  /// (API.md §3.3: on the server, Arabic folded, matched anywhere in the
  /// names or an alias, or equal to the code, and ranked). A blank [search]
  /// isn't sent.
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
    final items = searchDestinations(list.items, query);
    if (identical(items, list.items)) return list;
    return DestinationList(items: items, total: items.length);
  }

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
      filterBy: details.offers.filterBy,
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

/// The server's destination search (API.md §3.3), without its aliases, for
/// the mock: [query] and the names are folded with [foldSearchText]; a
/// destination matches when the query is anywhere in its Arabic `name` or
/// English `name_alt`, or equals its `code`. Matches are ranked by their best
/// value: equal to it (or the code), then it starts with the query, then a
/// word does (also counting from after ال), then anywhere. Ties keep the
/// order of [items]. A query that folds to nothing returns [items] itself.
List<Destination> searchDestinations(List<Destination> items, String query) {
  final q = foldSearchText(query);
  if (q.isEmpty) return items;

  final ranked = <({int rank, int index, Destination d})>[];
  for (final (index, d) in items.indexed) {
    final rank = _destinationRank(d, q);
    if (rank != null) ranked.add((rank: rank, index: index, d: d));
  }
  ranked.sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.index - b.index);
  return [for (final r in ranked) r.d];
}

int? _destinationRank(Destination d, String q) {
  int? best = foldSearchText(d.code) == q ? 0 : null;
  for (final value in [d.name, ?d.nameAlt]) {
    final rank = _valueRank(foldSearchText(value), q);
    if (rank != null && (best == null || rank < best)) best = rank;
  }
  return best;
}

final _wordBreak = RegExp(r'[\s\-]+');

int? _valueRank(String value, String q) {
  if (value.isEmpty || !value.contains(q)) return null;
  if (value == q) return 0;
  if (value.startsWith(q)) return 1;
  for (final word in value.split(_wordBreak)) {
    if (word.startsWith(q) ||
        (word.startsWith('ال') && word.substring(2).startsWith(q))) {
      return 2;
    }
  }
  return 3;
}
