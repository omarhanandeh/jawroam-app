// `data` of `GET /destinations/{slug}` (API.md §3.4): everything for the
// country page (02) and the region / global page (03).

import '../../../core/models/json_read.dart';
import '../../store/domain/destination.dart';
import 'package.dart';
import 'package_offers.dart';

/// A country a region or global destination covers (the sheet on 03).
class CoveredCountry {
  const CoveredCountry({
    required this.code,
    required this.name,
    required this.flagUrl,
  });

  /// Throws [FormatException] when `name` is missing.
  factory CoveredCountry.fromJson(Map<String, dynamic> json) {
    final name = readNonEmptyString(json['name']);
    if (name == null) throw FormatException('Invalid country: $json');
    return CoveredCountry(
      code: readString(json['code']) ?? '',
      name: name,
      flagUrl: readNonEmptyString(json['flag_url']),
    );
  }

  /// ISO 3166-1 alpha-2, for example `DE`.
  final String code;

  /// Localised by the API.
  final String name;
  final String? flagUrl;
}

/// The destination page.
class DestinationDetails {
  DestinationDetails({
    required this.destination,
    required this.coveredCountries,
    required List<Package> packages,
    required this.coveringRegions,
    PackageFilterBy filterBy = PackageFilterBy.days,
  }) : offers = PackageOffers(packages, filterBy: filterBy);

  /// Throws [FormatException] when `destination` is missing or invalid.
  /// Offers, countries and regions that can't be parsed (for example a
  /// package with an unknown `type`) are skipped.
  factory DestinationDetails.fromJson(Map<String, dynamic> json) {
    final destination = readMap(json['destination']);
    if (destination == null) {
      throw FormatException('Invalid destination details: $json');
    }
    return DestinationDetails(
      destination: Destination.fromJson(destination),
      coveredCountries: readList(
        json['covered_countries'],
        CoveredCountry.fromJson,
      ),
      packages: readList(json['packages'], Package.fromJson),
      coveringRegions: readList(json['covering_regions'], Destination.fromJson),
      filterBy: PackageFilterBy.parse(json['filter_by']),
    );
  }

  final Destination destination;

  /// Regions and global only; empty for a country.
  final List<CoveredCountry> coveredCountries;

  /// The offers, grouped into tabs and the chips of `filter_by`.
  final PackageOffers offers;

  /// Countries only: the regional plans that also cover this country (02).
  final List<Destination> coveringRegions;

  List<Package> get packages => offers.all;
}
