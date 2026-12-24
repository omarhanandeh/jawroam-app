// State of the Store tab (01): `GET /home` for the banners, the popular
// countries and the tab counts, and `GET /destinations?type=` for the
// Regions and Global tabs (API.md §3.2, §3.3).
//
// The names in both responses are localised by the server from
// `Accept-Language`, so both providers load again when the language changes.
// They don't retry on their own: the error state has a "try again" button.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../data/catalogue_repository.dart';
import '../domain/destination.dart';
import '../domain/home_data.dart';

Duration? _noRetry(int retryCount, Object error) => null;

/// `GET /home`.
final storeHomeProvider = FutureProvider<HomeData>((ref) {
  ref.watch(apiLanguageCodeProvider);
  return ref.watch(catalogueRepositoryProvider).fetchHome();
}, retry: _noRetry);

/// `GET /destinations?type=`: every destination of one type. The Regions and
/// Global tabs show the whole list (it's short); the Countries tab shows
/// `home.popular` instead.
final storeDestinationsProvider =
    FutureProvider.family<DestinationList, DestinationType>((ref, type) {
      ref.watch(apiLanguageCodeProvider);
      return ref.watch(catalogueRepositoryProvider).fetchDestinations(type);
    }, retry: _noRetry);

/// The Store's selected tab: Countries, Regions or Global. It survives
/// leaving and returning to the tab.
class StoreTabController extends Notifier<DestinationType> {
  @override
  DestinationType build() => DestinationType.country;

  void select(DestinationType type) => state = type;
}

final storeTabProvider = NotifierProvider<StoreTabController, DestinationType>(
  StoreTabController.new,
);

/// Loads the Store again: the home data and the list of the [tab] shown
/// (the Countries tab has no list of its own). Completes when both are done,
/// and throws when either failed (after both ended), for pull to refresh:
/// the page keeps what it shows and says the refresh failed.
Future<void> refreshStore(WidgetRef ref, DestinationType tab) async {
  final home = ref.refresh(storeHomeProvider.future);
  final list = tab == DestinationType.country
      ? null
      : ref.refresh(storeDestinationsProvider(tab).future);
  Object? failure;
  for (final load in [home, ?list]) {
    try {
      await load;
    } catch (e) {
      failure ??= e;
    }
  }
  if (failure != null) throw failure;
}
