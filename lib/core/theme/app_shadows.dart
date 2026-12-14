// Elevation tokens from docs/PLAN.md §2.5.

import 'package:flutter/material.dart';

/// Shadow levels exposed through the theme.
///
/// Read them with `AppShadows.of(context)`. Cards using [l1] also draw a
/// 1px border in `AppColors.border`; the shadow doesn't include it.
@immutable
class AppShadows extends ThemeExtension<AppShadows> {
  const AppShadows({
    required this.l1,
    required this.l2,
    required this.l3,
    required this.stickyFooter,
  });

  /// The only theme the MVP ships.
  static const AppShadows light = AppShadows(
    l1: [
      BoxShadow(
        color: Color(0x0F0A2540), // rgba(10,37,64,.06)
        offset: Offset(0, 2),
        blurRadius: 8,
        spreadRadius: -2,
      ),
      BoxShadow(
        color: Color(0x0A0A2540), // rgba(10,37,64,.04)
        offset: Offset(0, 1),
        blurRadius: 3,
      ),
    ],
    l2: [
      BoxShadow(
        color: Color(0x1F00A6B4), // rgba(0,166,180,.12)
        offset: Offset(0, 8),
        blurRadius: 20,
        spreadRadius: -4,
      ),
      BoxShadow(
        color: Color(0x0F0A2540), // rgba(10,37,64,.06)
        offset: Offset(0, 4),
        blurRadius: 10,
        spreadRadius: -2,
      ),
    ],
    l3: [
      BoxShadow(
        color: Color(0x2E0A2540), // rgba(10,37,64,.18)
        offset: Offset(0, 12),
        blurRadius: 28,
        spreadRadius: -6,
      ),
    ],
    stickyFooter: [
      BoxShadow(
        color: Color(0x0F0A2540), // rgba(10,37,64,.06)
        offset: Offset(0, -4),
        blurRadius: 16,
      ),
    ],
  );

  /// The [AppShadows] of the nearest theme.
  static AppShadows of(BuildContext context) =>
      Theme.of(context).extension<AppShadows>()!;

  /// Cards.
  final List<BoxShadow> l1;

  /// Active eSIM card, promos.
  final List<BoxShadow> l2;

  /// Sheets, floating WhatsApp button, modals.
  final List<BoxShadow> l3;

  /// Sticky footer bars.
  final List<BoxShadow> stickyFooter;

  @override
  AppShadows copyWith({
    List<BoxShadow>? l1,
    List<BoxShadow>? l2,
    List<BoxShadow>? l3,
    List<BoxShadow>? stickyFooter,
  }) {
    return AppShadows(
      l1: l1 ?? this.l1,
      l2: l2 ?? this.l2,
      l3: l3 ?? this.l3,
      stickyFooter: stickyFooter ?? this.stickyFooter,
    );
  }

  @override
  AppShadows lerp(covariant AppShadows? other, double t) {
    if (other == null) return this;
    return AppShadows(
      l1: BoxShadow.lerpList(l1, other.l1, t)!,
      l2: BoxShadow.lerpList(l2, other.l2, t)!,
      l3: BoxShadow.lerpList(l3, other.l3, t)!,
      stickyFooter: BoxShadow.lerpList(stickyFooter, other.stickyFooter, t)!,
    );
  }
}
