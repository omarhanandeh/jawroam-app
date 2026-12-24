// The Store's promo carousel: `home.banners[]` (API.md §3.2) in a
// [PromoCarousel], and what tapping each kind of banner does (T-1.5).
//
// - `country` / `region`: the destination page from `link.destination`,
//   02 or 03 chosen by `link.destination.type`.
// - `package`: the package's destination page, the same way, with
//   `?package_id=` so the page preselects it (when it's in the list).
// - `url`: a jawroam.com page the app has a screen for opens that screen
//   (the same mapping as App Links, app/deep_links.dart); any other URL
//   opens in the browser, with a toast when it can't be opened.
// - `none`, and any link missing what it needs: nothing.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/deep_links.dart';
import '../../../../app/router.dart';
import '../../../../core/utils/launchers.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/promo_carousel.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/home_data.dart';

/// The in-app location a banner opens, or `null` for a `url` or `none` link
/// and for a destination link without `link.destination`.
String? bannerLinkLocation(BannerLink link) {
  switch (link.type) {
    case BannerLinkType.country:
    case BannerLinkType.region:
    case BannerLinkType.package:
      final destination = link.destination;
      if (destination == null) return null;
      return AppRoutes.destination(
        destination.type,
        destination.slug,
        packageId: link.packageId,
      );
    case BannerLinkType.url:
    case BannerLinkType.none:
      return null;
  }
}

/// The in-app location of a `url` banner that points at a website page the
/// app has a screen for, or `null` (the browser opens it).
String? bannerUrlLocation(BannerLink link) {
  if (link.type != BannerLinkType.url) return null;
  final uri = Uri.tryParse(link.value?.trim() ?? '');
  if (uri == null || !isWebsiteUrl(uri)) return null;
  return webLinkLocation(uri);
}

/// Follows [link] from [context]: pushes the destination page (or the
/// website page's screen), or opens a `url` link with [launcher] (the
/// system's by default).
Future<void> openBannerLink(
  BuildContext context,
  BannerLink link, {
  UriLauncher? launcher,
}) async {
  final inApp = bannerUrlLocation(link);
  if (inApp != null) {
    // The eSIMs tab is another branch of the shell: switch to it rather
    // than push it over the Store.
    if (inApp == AppRoutes.esims || inApp.startsWith('${AppRoutes.esims}/')) {
      context.go(inApp);
    } else {
      context.push(inApp);
    }
    return;
  }
  if (link.type == BannerLinkType.url) {
    final opened = launcher == null
        ? await openExternalLink(link.value)
        : await openExternalLink(link.value, launcher: launcher);
    if (!opened && context.mounted) {
      AppToast.show(context, AppLocalizations.of(context)!.linkOpenFailed);
    }
    return;
  }
  final location = bannerLinkLocation(link);
  if (location != null) context.push(location);
}

class StoreBannerCarousel extends StatelessWidget {
  const StoreBannerCarousel({super.key, required this.banners, this.launcher});

  final List<HomeBanner> banners;

  /// Opens `url` banners; the system's by default. Tests pass their own.
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context) => PromoCarousel(
    slides: [
      for (final banner in banners)
        PromoSlide(
          imageUrl: banner.imageUrl,
          title: banner.title,
          // An inert slide for links that lead nowhere, so screen readers
          // don't announce a button.
          onTap: _leadsSomewhere(banner.link)
              ? () => openBannerLink(context, banner.link, launcher: launcher)
              : null,
        ),
    ],
  );

  static bool _leadsSomewhere(BannerLink link) =>
      link.type == BannerLinkType.url
      ? link.value != null
      : bannerLinkLocation(link) != null;
}
