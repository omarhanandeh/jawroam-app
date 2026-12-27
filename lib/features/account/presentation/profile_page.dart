// Profile / حسابي (11), from Stitch `84d0db7f`: the 64px tab-root bar, the
// profile card (avatar with initials and a verified badge, name, phone,
// "أضف إيميل" when the customer has no email, "تعديل الحساب"), the menu, then logout, delete account and the version
// (in debug builds with Crashlytics, a long press on it opens the test-crash
// sheet).
//
// - The bar has the notifications bell with the unread count while
//   `features.notifications_inbox` is on and the user is signed in; it opens
//   the inbox (11.7) in this tab. The frame's count badge on the
//   Notifications row is shown on the bell instead: that row is the push
//   settings (T-6.10).
// - Menu: My orders (with the `esims.awaiting_payment` count from
//   `/auth/me`), Language, Change password, Notifications (with
//   `push_notifications`; on or off, `PushSettingsTile`), Help. Saved
//   payment methods only shows with `saved_cards`.
// - Guests see the in-tab login prompt, then Language and Help, and the
//   version.
// - Logout asks first, then clears the session and goes to the Store.
// - Delete account runs `startDeleteAccount` (T-5.3); Language opens the
//   language sheet (11.3, T-5.4).

import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/config/app_config_provider.dart';
import '../../../core/diagnostics/crash_reporter.dart';
import '../../../core/locale/locale_provider.dart';
import '../../../core/models/user.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/bidi.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/guest_login_prompt.dart';
import '../../../core/widgets/menu_list.dart';
import '../../../core/widgets/menu_tile.dart';
import '../../../core/widgets/progress_dialog.dart';
import '../../../core/widgets/refresh_feedback.dart';
import '../../../dev/crash_test_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../../notifications/presentation/notification_bell.dart';
import '../../notifications/presentation/push_settings_tile.dart';
import '../../notifications/presentation/unread_count.dart';
import 'delete_account_dialog.dart';
import 'language_sheet.dart';
import 'profile_controller.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final user = ref.watch(sessionProvider.select((s) => s.user));
    final savedCards = ref.watch(
      remoteAppConfigProvider.select((c) => c.features.savedCards),
    );
    final languageName = ref.watch(localeProvider).languageCode == 'ar'
        ? t.languageNameArabic
        : t.languageNameEnglish;
    final version = ref.watch(clientInfoProvider).appVersion;

    final languageTile = MenuTile(
      icon: Symbols.language,
      label: t.profileMenuLanguage,
      value: languageName,
      onTap: () => showLanguageSheet(context),
    );
    final helpTile = MenuTile(
      icon: Symbols.support_agent,
      label: t.profileMenuHelp,
      onTap: () => context.push('${AppRoutes.account}/help'),
    );
    final reporter = ref.watch(crashReporterProvider);
    final versionLabel = Text(
      t.profileVersion(ltrIsolate(version)),
      style: AppTextStyles.labelSm.copyWith(
        color: AppColors.of(context).textMuted,
      ),
    );
    final versionText = Center(
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        // Hidden, debug builds with Crashlytics only: a long press opens
        // the test-crash sheet.
        child: kDebugMode && reporter.enabled
            ? GestureDetector(
                onLongPress: () => showCrashTestSheet(context, reporter),
                child: versionLabel,
              )
            : versionLabel,
      ),
    );

    final List<Widget> children;
    if (user == null) {
      children = [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: GuestLoginPrompt(from: AppRoutes.account),
        ),
        MenuList(children: [languageTile, helpTile]),
        versionText,
      ];
    } else {
      final awaiting = ref
          .watch(profileEsimCountsProvider)
          .value
          ?.awaitingPayment;
      children = [
        _ProfileCard(user: user),
        MenuList(
          children: [
            MenuTile(
              icon: Symbols.receipt_long,
              label: t.profileMenuOrders,
              badgeCount: awaiting,
              onTap: () => context.go(AppRoutes.esims),
            ),
            languageTile,
            MenuTile(
              icon: Symbols.lock_reset,
              label: t.profileMenuChangePassword,
              onTap: () => context.push('${AppRoutes.account}/password'),
            ),
            if (watchPushSettingsTile(ref)) const PushSettingsTile(),
            if (savedCards)
              MenuTile(
                icon: Symbols.credit_card,
                label: t.profileMenuPaymentMethods,
                onTap: () => context.push(AppRoutes.accountPaymentMethods),
              ),
            helpTile,
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton.danger(
                label: t.profileLogout,
                leadingIcon: Symbols.logout,
                expand: true,
                onPressed: () => _logout(context, ref),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: _DeleteAccountButton(
                  label: t.profileDeleteAccount,
                  onPressed: () => startDeleteAccount(context),
                ),
              ),
            ],
          ),
        ),
        versionText,
      ];
    }

    return Scaffold(
      appBar: AppTopBar.tabRoot(
        title: t.profileTitle,
        actions: const [
          NotificationBell(location: AppRoutes.accountNotifications),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (user == null) return;
          ref.invalidate(profileEsimCountsProvider);
          unawaited(ref.read(unreadNotificationsProvider.notifier).refresh());
          // The cached user stays on a failure; the toast says it's old.
          await refreshOrToast(
            context,
            () => ref.read(profileEsimCountsProvider.future),
          );
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final confirmed = await showConfirmDialog(
      context: context,
      title: t.profileLogoutConfirmTitle,
      message: t.profileLogoutConfirmMessage,
      confirmLabel: t.profileLogout,
      icon: Symbols.logout,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    // The two server calls can take seconds on a bad connection: a spinner
    // over the page, which also stops a second tap.
    await runWithProgress(
      context,
      label: t.profileLoggingOut,
      task: ref.read(sessionProvider.notifier).logout,
    );
    if (context.mounted) context.go(AppRoutes.store);
  }
}

/// The white card at the top: avatar, name, phone, "أضف إيميل" when there's
/// no email (not in the frame), "تعديل الحساب".
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rXl,
        boxShadow: AppShadows.of(context).l1,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.rXl,
        child: Stack(
          children: [
            // The soft glow in the end-side top corner.
            PositionedDirectional(
              top: -48,
              end: -48,
              child: IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.secondaryContainer.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(user: user),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.headlineMd.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _PhoneLine(user: user),
                        // Its 48px tap area makes the gaps around it.
                        if (user.hasEmail)
                          const SizedBox(height: AppSpacing.md)
                        else
                          const _AddEmailButton(),
                        AppButton.accentOutline(
                          label: t.profileEditAccount,
                          leadingIcon: Symbols.edit,
                          expand: true,
                          onPressed: () =>
                              context.push('${AppRoutes.account}/edit'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stitch's card shadow on 11 (`shadow-sm`).
const List<BoxShadow> _shadowSm = [
  BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 2),
];

/// 64px navy-to-teal circle with the initials, and a green check badge on
/// the bottom start corner when the phone is verified.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: AlignmentDirectional.bottomStart,
                end: AlignmentDirectional.topEnd,
                colors: [colors.primaryDark, colors.secondary],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  offset: Offset(0, 4),
                  blurRadius: 6,
                  spreadRadius: -1,
                ),
              ],
            ),
            child: ExcludeSemantics(
              child: Text(
                user.initials,
                style: AppTextStyles.headlineMd.copyWith(
                  color: Colors.white,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
          if (user.phoneVerified)
            PositionedDirectional(
              bottom: -4,
              start: -4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                  boxShadow: _shadowSm,
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: colors.success,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.check,
                    size: 14,
                    weight: 700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 🇯🇴 +962 79 123 4567 • موثّق
class _PhoneLine extends StatelessWidget {
  const _PhoneLine({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final style = AppTextStyles.labelMd.copyWith(
      color: colors.textBody,
      fontWeight: FontWeight.w500,
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: 2,
      children: [
        const ExcludeSemantics(
          child: Text('🇯🇴', style: TextStyle(fontSize: 16, height: 1)),
        ),
        Ltr(
          child: Text(
            '+${JordanPhone.callingCode} ${JordanPhone.format(user.phone)}',
            style: style,
          ),
        ),
        if (user.phoneVerified) ...[
          Container(
            width: 4,
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: colors.outlineVariant,
              shape: BoxShape.circle,
            ),
          ),
          Text(t.phoneVerified, style: style.copyWith(color: colors.success)),
        ],
      ],
    );
  }
}

/// "أضف إيميل": a small text button to the email field of 11.2.
class _AddEmailButton extends StatelessWidget {
  const _AddEmailButton();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return TextButton.icon(
      onPressed: () => context.push(AppRoutes.accountEditEmail),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.of(context).secondary,
        minimumSize: const Size(
          AppSpacing.minTouchTarget,
          AppSpacing.minTouchTarget,
        ),
        padding: EdgeInsets.zero,
      ),
      icon: const Icon(Symbols.mail, size: 16),
      label: Text(t.profileAddEmail, style: AppTextStyles.labelMd),
    );
  }
}

/// "حذف الحساب": a small red text button (12/600 at 80%).
class _DeleteAccountButton extends StatelessWidget {
  const _DeleteAccountButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: colors.error.withValues(alpha: 0.8),
        minimumSize: const Size(
          AppSpacing.minTouchTarget,
          AppSpacing.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
      child: Text(label, style: AppTextStyles.labelMd),
    );
  }
}
