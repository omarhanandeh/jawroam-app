// Terms (10.4) and Privacy (10.4a), from Stitch `12934cbc` and `3caf3ede`:
// the website's pages in the in-app web view, opened as full-screen dialogs
// (a close button, the centred title, the 3px progress bar). When a page
// can't load it shows the 10.4b error (`9fb3f443`) with retry; that state
// is [AppWebViewPage]'s.
//
// The URLs are `app-config.legal.terms_url` / `privacy_url` (API.md §3.1).
// The server sends them in the request's language, and the app reloads
// `/app-config` after a language switch, so the page follows the current
// language: when the URL changes while the page is open, the new one loads.
// Without a valid URL there's nothing to load, so the page shows an error
// (with no retry: retrying wouldn't change the URL).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/app_web_view_page.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';

/// The legal documents `/legal/:doc` opens.
enum LegalDoc {
  terms('terms'),
  privacy('privacy');

  const LegalDoc(this.slug);

  /// The route segment.
  final String slug;

  /// The document for a route segment, or `null`.
  static LegalDoc? tryParse(String? slug) {
    for (final doc in values) {
      if (doc.slug == slug) return doc;
    }
    return null;
  }
}

/// The `/legal/:doc` route.
class LegalPage extends ConsumerWidget {
  const LegalPage({super.key, required this.doc});

  final LegalDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final title = switch (doc) {
      LegalDoc.terms => t.legalTermsTitle,
      LegalDoc.privacy => t.legalPrivacy,
    };
    final url = webPageUri(
      ref.watch(
        remoteAppConfigProvider.select(
          (config) => switch (doc) {
            LegalDoc.terms => config.legal.termsUrl,
            LegalDoc.privacy => config.legal.privacyUrl,
          },
        ),
      ),
    );
    if (url == null) return _NoUrl(title: title);
    return AppWebViewPage(title: title, url: url);
  }
}

/// No URL in app-config: the same bar, and the generic error.
class _NoUrl extends StatelessWidget {
  const _NoUrl({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppTopBar(
        title: title,
        showBack: false,
        actions: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(Symbols.close, size: 24, color: colors.primary),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: const Center(child: ErrorView()),
          ),
        ),
      ),
    );
  }
}
