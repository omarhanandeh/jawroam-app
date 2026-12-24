// What pull to refresh does when it fails: keeps what's on screen and says
// so in a toast.
//
// `RefreshIndicator` only waits for its future to end. A future that fails
// with nobody listening is an uncaught error, which the app reports to
// crash reporting as fatal, and the customer sees nothing at all.

import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import 'app_toast.dart';

/// Runs [refresh] for a `RefreshIndicator`'s `onRefresh`. Never throws: on
/// failure it shows [message] (default: "couldn't refresh this page").
Future<void> refreshOrToast(
  BuildContext context,
  Future<Object?> Function() refresh, {
  String? message,
}) async {
  try {
    await refresh();
  } catch (_) {
    if (!context.mounted) return;
    AppToast.show(
      context,
      message ?? AppLocalizations.of(context)!.refreshFailed,
    );
  }
}
