// The in-tab login prompt for guests on شرائحي (11.1) and حسابي (11)
// (PLAN §1.2 "Guest tabs"). Stitch has no guest frame for these tabs, so it
// reuses the 11.1a empty state.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import 'app_button.dart';
import 'empty_state.dart';

/// An [EmptyState] with a "Log in" button that opens
/// `/auth/login?from=<from>`, so signing in returns to the same tab.
///
/// [from] defaults to the current location.
class GuestLoginPrompt extends StatelessWidget {
  const GuestLoginPrompt({
    super.key,
    this.from,
    this.icon = Symbols.account_circle,
    this.title,
    this.subtitle,
  });

  final String? from;
  final IconData icon;

  /// Defaults to "سجّل دخولك" / "Log in to continue".
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return EmptyState(
      icon: icon,
      title: title ?? t.guestPromptTitle,
      subtitle: subtitle ?? t.guestPromptSubtitle,
      action: AppButton.primary(
        label: t.actionLogin,
        leadingIcon: Symbols.login,
        mirrorIconsInRtl: true,
        onPressed: () {
          final here = from ?? GoRouterState.of(context).uri.toString();
          context.go(AppRoutes.loginLocation(from: here));
        },
      ),
    );
  }
}
