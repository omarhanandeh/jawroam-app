// The Store's header (Stitch 01): a white 64px bar with a bottom border,
// the logo and wordmark on the start side and, for guests, "تسجيل الدخول"
// on the end side.
//
// Signed in (01a, Stitch `28155919`), the Login button goes. With
// `features.notifications_inbox`, the end side has the notifications bell
// with the unread count, which opens the inbox (11.7) in the Store tab;
// without it, the end side stays empty. The header follows the session
// live: signing in or out while the Store is open shows or hides Login and
// the bell at once.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/brand/brand_assets.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../notifications/presentation/notification_bell.dart';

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
                if (signedIn)
                  const NotificationBell(location: AppRoutes.storeNotifications)
                else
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

/// The full logo for light backgrounds ([BrandAssets.logo], or
/// [BrandAssets.logoAr] in Arabic), 36 px tall.
class _Brand extends StatelessWidget {
  const _Brand();

  static const double logoHeight = 36;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final brand = Semantics(
      header: true,
      label: t.appTitle,
      excludeSemantics: true,
      child: SvgPicture.asset(
        BrandAssets.logoFor(Localizations.localeOf(context)),
        height: logoHeight,
        width: logoHeight * BrandAssets.logoAspectRatio,
        excludeFromSemantics: true,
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
