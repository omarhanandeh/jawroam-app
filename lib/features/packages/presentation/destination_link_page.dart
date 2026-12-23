// A website destination link on its way to its page (deep_links.dart): the
// link's slug doesn't say country or region, so this asks
// `GET /destinations/{slug}` (API.md §3.4) and opens 02 for a country, 03
// for a region or the global plan, with the link's package preselected.
//
// Loading shows skeleton rows; an unknown slug (404) goes to the Store; any
// other error shows the error with retry.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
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

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(destinationDetailsProvider(widget.slug));
    final failed =
        result.hasError && !result.isLoading && !_isNotFound(result.error);
    return Scaffold(
      appBar: const AppTopBar(),
      body: failed
          ? SingleChildScrollView(
              child: ErrorView(
                error: result.error,
                onRetry: () =>
                    ref.invalidate(destinationDetailsProvider(widget.slug)),
              ),
            )
          : ListView(
              physics: const NeverScrollableScrollPhysics(),
              children: const [SkeletonRow(), SkeletonRow(), SkeletonRow()],
            ),
    );
  }
}
