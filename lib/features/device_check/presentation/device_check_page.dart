// The device check (09) in the MVP: the website's device page,
// `app-config.links.devices_url` (API.md §3.1), in the in-app web view.
// The native catalogue and the 09.1–09.3 sheets are Post-MVP.
//
// The server sends the URL in the request's language, and the app reloads
// `/app-config` after a language switch, so the page follows the current
// language: when the URL changes while the page is open, the new one loads.
//
// Without a URL there's nothing to open: the router doesn't open this page
// then (it goes to the Store), and the compat banner has no "Check" link.
// If the URL goes away while the page is open, it shows an error instead
// of a broken page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/app_web_view_page.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';

/// `links.devices_url` as an `http` / `https` URI, or `null` when it's
/// missing or invalid.
Uri? deviceCheckUri(String? devicesUrl) {
  final uri = Uri.tryParse(devicesUrl?.trim() ?? '');
  if (uri == null || uri.host.isEmpty) return null;
  if (!uri.isScheme('http') && !uri.isScheme('https')) return null;
  return uri;
}

class DeviceCheckPage extends ConsumerWidget {
  const DeviceCheckPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final url = deviceCheckUri(
      ref.watch(
        remoteAppConfigProvider.select((config) => config.links.devicesUrl),
      ),
    );
    if (url == null) {
      return Scaffold(
        appBar: AppTopBar(title: t.deviceCheckTitle),
        body: const SingleChildScrollView(child: ErrorView()),
      );
    }
    return AppWebViewPage(title: t.deviceCheckTitle, url: url);
  }
}
