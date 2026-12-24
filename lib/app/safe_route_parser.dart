// Keeps a location that can't be decoded away from go_router.
//
// A path or query with broken percent-encoding (a UTF-8 sequence cut short,
// as in `/store/country/%E0%A4`) makes `Uri` throw when it's read. go_router
// reads path parameters while it matches routes, before any redirect or
// error page, so the navigation would fail with an uncaught error. Such a
// location becomes the Store here, before go_router sees it.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'router.dart';

/// Whether [uri]'s path and query can be read without throwing.
bool uriDecodes(Uri uri) {
  try {
    uri.pathSegments;
    uri.queryParameters;
    return true;
  } on FormatException {
    return false;
  } on ArgumentError {
    return false;
  }
}

/// go_router's parser, with locations that don't decode sent to the Store.
class SafeRouteInformationParser
    extends RouteInformationParser<RouteMatchList> {
  SafeRouteInformationParser(this._inner);

  final RouteInformationParser<RouteMatchList> _inner;

  @override
  Future<RouteMatchList> parseRouteInformationWithDependencies(
    RouteInformation routeInformation,
    BuildContext context,
  ) {
    final safe = uriDecodes(routeInformation.uri)
        ? routeInformation
        // No state: go_router reads it as a plain `go`.
        : RouteInformation(uri: Uri(path: AppRoutes.store));
    return _inner.parseRouteInformationWithDependencies(safe, context);
  }

  @override
  RouteInformation? restoreRouteInformation(RouteMatchList configuration) =>
      _inner.restoreRouteInformation(configuration);
}
