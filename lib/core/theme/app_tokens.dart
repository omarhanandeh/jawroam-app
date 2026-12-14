// Spacing, size and radius tokens from docs/PLAN.md §2.3–2.4.

import 'package:flutter/widgets.dart';

/// Spacing and fixed sizes.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;

  /// Horizontal margin of every screen.
  static const double screenMargin = 16;

  /// Gap between grid items.
  static const double gutter = 12;

  /// Minimum width and height of anything tappable.
  static const double minTouchTarget = 48;

  /// Bottom tab bar height, not counting the safe area.
  static const double tabBarHeight = 64;

  /// App bar height.
  static const double appBarHeight = 56;

  /// App bar height on the Profile tab.
  static const double appBarHeightProfile = 64;

  /// Padding inside sticky CTA bars.
  static const double stickyCtaPadding = 16;

  /// [screenMargin] on both sides.
  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screenMargin,
  );
}

/// Corner radii.
abstract final class AppRadius {
  /// Network badge (5G).
  static const double sm = 4;

  /// Status tags, chips, copy rows, QR frame, small buttons.
  static const double md = 8;

  /// Buttons, inputs, cards, list rows, OTP boxes.
  static const double lg = 12;

  /// Hero and profile cards, cards inside sheets.
  static const double xl = 16;

  /// Bottom sheets (top corners only).
  static const double sheet = 24;

  /// Pills, duration chips, FAB, avatar, badges.
  static const double full = 9999;

  static const BorderRadius rSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius rMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius rLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius rXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius rSheet = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius rFull = BorderRadius.all(Radius.circular(full));
}
