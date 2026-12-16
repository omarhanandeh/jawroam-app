// State of a destination page (02, 03): `GET /destinations/{slug}`
// (API.md §3.4) and what the customer picked: the Data / Unlimited tab, the
// duration chip and the package.
//
// The selection is a plain value ([PackagesSelection]) that the page keeps;
// every change goes through it, so the rules below are tested without a
// widget:
//
// - The first offer is preselected, unless `?package_id=` (a package
//   banner, T-1.5) matches an offer in the list; then that offer and its
//   tab are.
// - Changing tab shows "All" and selects the offer picked on that tab
//   before, or its first one.
// - Picking a duration keeps the selected offer when it has that duration,
//   otherwise selects the first offer that has it.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../core/network/dio_provider.dart';
import '../../store/data/catalogue_repository.dart';
import '../domain/destination_details.dart';
import '../domain/package.dart';
import '../domain/package_offers.dart';

/// `GET /destinations/{slug}`. Names are localised by the server, so it
/// loads again when the language changes. No automatic retry: the error
/// has a button.
final destinationDetailsProvider = FutureProvider.autoDispose
    .family<DestinationDetails, String>((ref, slug) {
      ref.watch(apiLanguageCodeProvider);
      return ref.watch(catalogueRepositoryProvider).fetchDestination(slug);
    }, retry: (_, _) => null);

/// What the customer picked on a destination page.
class PackagesSelection {
  const PackagesSelection._(
    this._picked, {
    required this.tab,
    required this.days,
    required this.offerId,
  });

  /// The opening selection for [offers]: the offer of [packageId] when it's
  /// in the list, otherwise the first offer of the first tab. With no
  /// offers, nothing is selected.
  factory PackagesSelection.initial(PackageOffers offers, {int? packageId}) {
    final linked = packageId == null ? null : offers.firstOfPackage(packageId);
    final tab = linked?.type ?? offers.initialTab;
    final offer =
        linked ?? (tab == null ? null : _firstOrNull(offers.ofType(tab)));
    return PackagesSelection._(
      {if (offer != null) offer.type: offer.offerId},
      tab: tab,
      days: null,
      offerId: offer?.offerId,
    );
  }

  /// The active tab, or `null` when there are no offers.
  final PackageType? tab;

  /// The selected duration chip; `null` is "All".
  final int? days;

  /// The selected offer's `offer_id`, or `null` when there are no offers.
  final String? offerId;

  /// The offer last picked on each tab, so going back to a tab keeps it.
  final Map<PackageType, String> _picked;

  /// The offers shown under the chips.
  List<Package> visible(PackageOffers offers) =>
      tab == null ? const [] : offers.filter(tab!, days: days);

  /// The selected offer, or `null`.
  Package? selected(PackageOffers offers) {
    for (final p in offers.all) {
      if (p.offerId == offerId) return p;
    }
    return null;
  }

  PackagesSelection selectTab(PackageOffers offers, PackageType next) {
    if (next == tab || offers.ofType(next).isEmpty) return this;
    final list = offers.ofType(next);
    final remembered = _picked[next];
    final offer = remembered != null && list.any((p) => p.offerId == remembered)
        ? remembered
        : list.first.offerId;
    return PackagesSelection._(
      {..._picked, next: offer},
      tab: next,
      days: null,
      offerId: offer,
    );
  }

  PackagesSelection selectDays(PackageOffers offers, int? next) {
    final tab = this.tab;
    if (tab == null || next == days) return this;
    final list = offers.filter(tab, days: next);
    if (list.isEmpty) return this;
    final offer = list.any((p) => p.offerId == offerId)
        ? offerId!
        : list.first.offerId;
    return PackagesSelection._(
      {..._picked, tab: offer},
      tab: tab,
      days: next,
      offerId: offer,
    );
  }

  PackagesSelection selectOffer(Package offer) {
    if (offer.type != tab) return this;
    return PackagesSelection._(
      {..._picked, offer.type: offer.offerId},
      tab: tab,
      days: days,
      offerId: offer.offerId,
    );
  }

  static Package? _firstOrNull(List<Package> list) =>
      list.isEmpty ? null : list.first;
}

/// Where "Continue" goes for [offer] on the page of [slug]:
/// `/checkout?package_id=&days=&slug=`, always with the offer's `days` (the
/// server ignores it when it isn't needed, API.md §6.1). The app never
/// parses `offer_id`.
String checkoutLocationFor(Package offer, {String? slug}) =>
    AppRoutes.checkoutLocation(
      packageId: offer.packageId,
      days: offer.days,
      slug: slug,
    );
