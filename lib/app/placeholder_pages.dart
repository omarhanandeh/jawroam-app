// Placeholder pages for every MVP route until each screen is built.
//
// They show the screen number from PLAN §1.1 and the location, which aren't
// user-facing text, so they need no translations.

import 'package:flutter/material.dart';

import '../core/widgets/app_top_bar.dart';

/// A screen that isn't built yet.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.screen,
    required this.uri,
    this.message,
  });

  /// The screen number, for example `02`.
  final String screen;
  final Uri uri;

  /// An optional (translated) message, for example why login opened.
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: screen),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(uri.toString(), textDirection: TextDirection.ltr),
            if (message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(message!, textAlign: TextAlign.center),
              ),
          ],
        ),
      ),
    );
  }
}
