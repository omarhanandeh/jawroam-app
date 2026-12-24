// State of All destinations (01.1): the `?tab=` and `?focus=` queries, and
// `GET /destinations?type=&search=` (API.md §3.3) for one tab and search.
//
// The page keeps the tab and the search text; each (tab, search) pair is its
// own request. Names are localised by the server, so results load again
// when the language changes. No automatic retry: the error has a button.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../core/network/dio_provider.dart';
import '../data/catalogue_repository.dart';
import '../domain/destination.dart';

/// One request of 01.1: the tab's type and the trimmed search ('' for none).
typedef DestinationQuery = ({DestinationType type, String search});

/// The longest `search` the API takes (API.md §3.3); a longer one is a 422.
const int destinationSearchMaxLength = 50;

/// [search] cut to [destinationSearchMaxLength] characters, as the server
/// counts them (code points).
String capDestinationSearch(String search) {
  final runes = search.runes;
  if (runes.length <= destinationSearchMaxLength) return search;
  return String.fromCharCodes(runes.take(destinationSearchMaxLength)).trim();
}

/// `GET /destinations?type=&search=`. Disposed when no longer shown, so old
/// searches don't pile up.
final allDestinationsProvider = FutureProvider.autoDispose
    .family<DestinationList, DestinationQuery>((ref, query) {
      ref.watch(apiLanguageCodeProvider);
      return ref
          .watch(catalogueRepositoryProvider)
          .fetchDestinations(query.type, search: query.search);
    }, retry: (_, _) => null);

/// What 01.1 opens with, from its location's query.
class AllDestinationsArgs {
  const AllDestinationsArgs({
    this.tab = DestinationType.country,
    this.focusSearch = false,
  });

  /// `?tab=countries|regions|global` (the values of
  /// [AppRoutes.destinationsTab]); anything else is Countries.
  /// `?focus=search` focuses the search box, as the Store's search does.
  factory AllDestinationsArgs.fromQuery(Map<String, String> query) {
    var tab = DestinationType.country;
    for (final type in DestinationType.values) {
      if (AppRoutes.destinationsTab(type) == query['tab']) tab = type;
    }
    return AllDestinationsArgs(
      tab: tab,
      focusSearch: query['focus'] == 'search',
    );
  }

  final DestinationType tab;
  final bool focusSearch;

  @override
  bool operator ==(Object other) =>
      other is AllDestinationsArgs &&
      other.tab == tab &&
      other.focusSearch == focusSearch;

  @override
  int get hashCode => Object.hash(tab, focusSearch);
}
