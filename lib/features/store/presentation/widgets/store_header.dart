// The Store's header (Stitch 01): a white 64px bar with a bottom border,
// the logo and wordmark on the start side and, for guests, "تسجيل الدخول"
// on the end side.
//
// Signed in (01a, Stitch `28155919`), the Login button goes and the end
// side stays empty. The frame puts a notifications bell with an unread dot
// there; it stays hidden until the Notifications inbox ships (Post-MVP,
// PLAN §6 steps 20 and 36). The header follows the session live: signing
// in or out while the Store is open shows or hides Login at once.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/app_localizations.dart';

class StoreHeader extends ConsumerWidget implements PreferredSizeWidget {
  const StoreHeader({super.key});

  static const double height = 64;

  /// The height under the status bar; the `Scaffold` adds the status bar.
  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final signedIn = ref.watch(sessionProvider.select((s) => s.isSignedIn));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Row(
              children: [
                // Expanded, so large text shrinks the wordmark, not Login.
                const Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Brand(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (!signedIn)
                  _LoginButton(
                    label: t.actionLogin,
                    onTap: () => context.push(
                      AppRoutes.loginLocation(from: AppRoutes.store),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo (the app icon: the emblem on navy) and the wordmark.
class _Brand extends StatelessWidget {
  const _Brand();

  static const String emblemAsset = 'assets/images/splash_emblem.svg';
  static const double logoSize = 36;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final brand = Semantics(
      header: true,
      label: t.appTitle,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: logoSize,
            height: logoSize,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              gradient: AppPalette.navyGradient,
              borderRadius: AppRadius.rMd,
            ),
            child: SvgPicture.asset(emblemAsset, excludeFromSemantics: true),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              t.appTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.headlineLg.copyWith(
                fontSize: 20,
                height: 1,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
    // Debug builds only: a way into the widget gallery (T-0.21). The route
    // doesn't exist in release builds.
    if (!kDebugMode) return brand;
    return GestureDetector(
      // Not a control for screen readers: it's a hidden developer shortcut.
      excludeFromSemantics: true,
      onLongPress: () => context.push(AppRoutes.devGallery),
      child: brand,
    );
  }
}

/// "تسجيل الدخول": bold `primary` text, at least 48px to tap.
class _LoginButton extends StatelessWidget {
  const _LoginButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.rMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTextStyles.labelLg.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
