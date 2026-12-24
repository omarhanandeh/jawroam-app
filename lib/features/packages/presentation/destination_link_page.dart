// A website destination link on its way to its page (deep_links.dart): the
// link's slug doesn't say country or region, so this asks
// `GET /destinations/{slug}` (API.md §3.4) and opens 02 for a country, 03
// for a region or the global plan, with the link's package preselected.
//
// Loading shows skeleton rows; an unknown slug (404) goes to the Store; any
// other error shows the error with retry and "back to the store". The bar
// always has its back button, which goes to the Store when a link opened
// the page with nothing under it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/destination_details.dart';
import 'destination_packages_controller.dart';

class DestinationLinkPage extends ConsumerStatefulWidget {
  const DestinationLinkPage({super.key, required this.slug, this.packageId});

  /// The slug from the link; the page opened uses the server's slug.
  final String slug;

  /// `?package=` of the link, preselected on the page.
  final int? packageId;

  @override
  ConsumerState<DestinationLinkPage> createState() =>
      _DestinationLinkPageState();
}

class _DestinationLinkPageState extends ConsumerState<DestinationLinkPage> {
  bool _left = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<DestinationDetails>>(
      destinationDetailsProvider(widget.slug),
      (_, next) {
        if (next.isLoading) return;
        final details = next.value;
        if (details != null) {
          final destination = details.destination;
          _leave(
            AppRoutes.destination(
              destination.type,
              destination.slug,
              packageId: widget.packageId,
            ),
          );
        } else if (_isNotFound(next.error)) {
          _leave(AppRoutes.store);
        }
      },
      fireImmediately: true,
    );
  }

  static bool _isNotFound(Object? error) =>
      error is ApiException &&
      (error.statusCode == 404 || error.errorCode == 'destination_not_found');

  /// Replaces this page with [location]: in place when it was pushed (a
  /// banner), otherwise as the whole location (a link from outside).
  void _leave(String location) {
    if (_left) return;
    _left = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.of(context);
      if (router.canPop()) {
        router.pushReplacement(location);
      } else {
        router.go(location);
      }
    });
  }

  /// Back to the page under this one (a banner opened it), or to the Store.
  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.store);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(destinationDetailsProvider(widget.slug));
    final failed =
        result.hasError && !result.isLoading && !_isNotFound(result.error);
    return Scaffold(
      // Opened from a link there's nothing under this page: the back
      // button then goes to the Store, so a failed load isn't a dead end.
      appBar: AppTopBar(showBack: true, onBack: _back),
      body: failed
          ? SingleChildScrollView(
              child: ErrorView(
                error: result.error,
                onRetry: () =>
                    ref.invalidate(destinationDetailsProvider(widget.slug)),
                secondaryLabel: AppLocalizations.of(context)!
                    .checkoutBackToStore,
                onSecondary: () => context.go(AppRoutes.store),
              ),
            )
          : ListView(
              physics: const NeverScrollableScrollPhysics(),
              children: const [SkeletonRow(), SkeletonRow(), SkeletonRow()],
            ),
    );
  }
}
