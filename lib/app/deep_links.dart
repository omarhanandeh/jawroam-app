// Website links opened in the app: Android App Links and iOS Universal
// Links for jawroam.com, and `url` banners that point at the website.
//
// The website's paths (`/{locale}/esim/{slug}`, …) become app locations:
//
// | Website                                   | App                          |
// |-------------------------------------------|------------------------------|
// | `/{locale}/esim/{slug}?package={id}`      | 02 or 03, `?package_id={id}` |
// | `/esim/{slug}` (no locale)                | the same                     |
// | `/{locale}/countries/{slug}` (legacy)     | the same                     |
// | `/{locale}/countries/search`              | All destinations (01.1)      |
// | `/{locale}/account/orders`                | eSIMs tab (11.1)             |
// | `/{locale}/account/orders/{id}`           | `/esims/{id}` (11.1.1)       |
// | `/{locale}/checkout/cliq/{orderId}`       | `/checkout/pending/{id}` (06)|
// | anything else on the website              | `/store` (links), browser (banners) |
//
// A destination slug doesn't say whether it's a country or a region, so it
// goes to [AppRoutes.destinationLink] first, which asks
// `GET /destinations/{slug}` and then opens the right page.
//
// The `{locale}` of the link is ignored: the app keeps the language the user
// chose. Sign-in comes from the router's `[auth]` guard (order pages).

import 'router.dart';

/// The website's hosts the app opens links for. Keep in step with the
/// Android intent filter and the iOS Associated Domains entitlement.
const Set<String> webLinkHosts = {'jawroam.com', 'www.jawroam.com'};

const Set<String> _webLocales = {'ar', 'en'};

/// Whether [uri] is a page of the website: `http(s)://jawroam.com/…` or
/// `www.jawroam.com`.
bool isWebsiteUrl(Uri uri) =>
    (uri.isScheme('https') || uri.isScheme('http')) &&
    webLinkHosts.contains(uri.host.toLowerCase());

/// The app location for a website page the app has a screen for, or `null`.
///
/// [uri] is a full website URL, or the path and query of one (the platform
/// hands a deep link to the router either way). A URL of another host is
/// `null`.
///
/// A path with broken percent-encoding (`/ar/esim/%E0%A4`) is `null` too:
/// it names no page.
String? webLinkLocation(Uri uri) {
  if (uri.hasAuthority && !isWebsiteUrl(uri)) return null;
  final decoded = _segments(uri);
  if (decoded == null) return null;
  final segments = decoded.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;

  // `/esim/{slug}` without a locale: the website redirects it the same way.
  if (segments.length == 2 && segments[0] == 'esim') {
    return _destination(segments[1], uri);
  }
  if (!_webLocales.contains(segments[0])) return null;
  final rest = segments.sublist(1);

  return switch (rest) {
    ['esim', final slug] => _destination(slug, uri),
    ['countries', 'search'] => AppRoutes.storeDestinations,
    ['countries', final slug] => _destination(slug, uri),
    ['account', 'orders'] => AppRoutes.esims,
    ['account', 'orders', final id] => _orderId(id, AppRoutes.esimDetails),
    ['checkout', 'cliq', final id] => _orderId(id, AppRoutes.checkoutPending),
    _ => null,
  };
}

/// Whether [uri] is a website link the router must map: a website URL, or a
/// path that starts with one of the website's locales or `/esim/`. App
/// routes never do.
bool isWebLink(Uri uri) {
  if (uri.hasAuthority) return isWebsiteUrl(uri);
  // The first segment as written: a later one may not decode.
  final first = uri.path
      .split('/')
      .firstWhere((s) => s.isNotEmpty, orElse: () => '');
  return _webLocales.contains(first) || first == 'esim';
}

/// [uri]'s decoded path segments, or `null` when its percent-encoding is
/// broken (decoding throws).
List<String>? _segments(Uri uri) {
  try {
    return uri.pathSegments;
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}

/// Where the router sends a website link: its screen, or the Store when
/// the app has none. `null` when [uri] isn't a website link.
String? webLinkRedirect(Uri uri) {
  if (!isWebLink(uri)) return null;
  return webLinkLocation(uri) ?? AppRoutes.store;
}

String? _destination(String slug, Uri uri) {
  if (slug.isEmpty) return null;
  return AppRoutes.destinationLinkLocation(slug, packageId: _packageId(uri));
}

/// `?package=` as an id; `null` without one, or when the query doesn't
/// decode.
int? _packageId(Uri uri) {
  try {
    return int.tryParse(uri.queryParameters['package'] ?? '');
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}

String? _orderId(String raw, String Function(int id) location) {
  final id = int.tryParse(raw);
  return id == null || id <= 0 ? null : location(id);
}
