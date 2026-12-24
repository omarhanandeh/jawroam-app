// How the customer installs the eSIM (PLAN §3 `InstallCard`, TASKS T-3.8):
// a white card (radius 12, 1px border, L1 shadow, 16px padding, 12px gaps)
// built from `order.esim.install` (API.md §2.4).
//
// Three looks, from Stitch:
// - [InstallCardLook.compact] (06a): "ثبّت الشريحة هلأ" with a line under
//   it, navy "تثبيت سريع", the quick-install hint, and an outlined
//   "عرض رمز QR" that opens the QR part below it.
// - [InstallCardLook.notInstalled] (11.1.1b): "التثبيت", the "sent on
//   WhatsApp" line, navy "تثبيت سريع", the hint, an "أو امسح الرمز"
//   divider, the 180px QR, "امسح الرمز من جهاز ثاني", "حفظ الصورة" and the
//   install-steps row.
// - [InstallCardLook.installed] (11.1.1c): the green "installed" line,
//   "تثبيت سريع" as an outline, a 160px QR, the amber reinstall warning,
//   "حفظ الصورة" and the install-steps row.
//
// While `install.available` is `false` every look shows "being prepared"
// instead (the page polls, T-3.10 / T-4.5). With a `preparingTimeout`, the
// spinner gives way after that long to "the install details are late" and
// a "contact us" button: an active eSIM without its LPA is never polled,
// so it would spin for ever.
//
// Differences from Stitch, on purpose:
// - The 06a subtitle doesn't say "the validity starts when you arrive": that
//   depends on the package's `validity_starts`.
// - Without an install link for this platform, quick install and its hint
//   are left out, and the compact look shows the QR straight away.
// - A share button sits at the end of the title when there's a
//   `share_url` (the website's install page); the frames have an empty slot
//   there.
// - The install-steps icon circle is `secondary` on both 11.1.1b and
//   11.1.1c (11.1.1c draws it in cyanLight; PLAN §0 #5).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/checkout/domain/order.dart' show EsimInstall;
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import '../utils/launchers.dart';
import '../utils/phone.dart';
import 'app_button.dart';
import 'app_toast.dart';
import 'qr_view.dart';
import 'whatsapp_fab.dart' show WhatsAppLogo;

export 'qr_view.dart' show ShareLauncher, defaultShareLauncher;

enum InstallCardLook {
  /// 06a: QR behind "عرض رمز QR".
  compact,

  /// 11.1.1b: ready to install.
  notInstalled,

  /// 11.1.1c: the eSIM is active, so it's on the phone.
  installed,
}

class InstallCard extends StatefulWidget {
  const InstallCard({
    super.key,
    required this.install,
    this.look = InstallCardLook.notInstalled,
    this.whatsappPhone,
    this.onInstallSteps,
    this.platform,
    this.launcher,
    this.share = defaultShareLauncher,
    this.preparingTimeout,
    this.onContactSupport,
  });

  final EsimInstall install;
  final InstallCardLook look;

  /// How long "being prepared" may show before the card says the install
  /// details are late. `null` (the default) keeps the spinner: for a page
  /// that polls until they arrive.
  final Duration? preparingTimeout;

  /// The "contact us" button of the late state; `null` hides it (no
  /// support link).
  final VoidCallback? onContactSupport;

  /// The user's phone (E.164) for the "sent on WhatsApp" line. `null` hides
  /// the line. Not shown in the compact look (06a has its own chip).
  final String? whatsappPhone;

  /// Opens the install guide. `null` hides the install-steps row.
  final VoidCallback? onInstallSteps;

  /// Picks the quick-install link; the theme's platform by default.
  final TargetPlatform? platform;

  /// Opens the quick-install link; `url_launcher` when `null`.
  final UriLauncher? launcher;

  /// Opens the share sheet for "Save image" and the install link.
  final ShareLauncher share;

  @override
  State<InstallCard> createState() => _InstallCardState();
}

class _InstallCardState extends State<InstallCard> {
  bool _qrOpen = false;
  bool _saving = false;

  /// "Being prepared" has shown for [InstallCard.preparingTimeout].
  bool _late = false;
  Timer? _lateTimer;

  EsimInstall get _install => widget.install;

  @override
  void initState() {
    super.initState();
    _watchPreparing();
  }

  @override
  void didUpdateWidget(InstallCard old) {
    super.didUpdateWidget(old);
    _watchPreparing();
  }

  @override
  void dispose() {
    _lateTimer?.cancel();
    super.dispose();
  }

  /// Counts [InstallCard.preparingTimeout] from when "being prepared" first
  /// shows; a refresh that still has no install data doesn't start it
  /// again.
  void _watchPreparing() {
    final timeout = widget.preparingTimeout;
    if (timeout == null || _install.available) {
      _lateTimer?.cancel();
      _lateTimer = null;
      _late = false;
      return;
    }
    if (_late || _lateTimer != null) return;
    _lateTimer = Timer(timeout, () {
      _lateTimer = null;
      if (mounted) setState(() => _late = true);
    });
  }

  String? _quickInstallUrl(BuildContext context) {
    final platform = widget.platform ?? Theme.of(context).platform;
    return switch (platform) {
      TargetPlatform.iOS => _install.iosInstallUrl,
      TargetPlatform.android => _install.androidInstallUrl,
      _ => null,
    };
  }

  Future<void> _quickInstall(String url) async {
    final failed = AppLocalizations.of(context)!.installOpenFailed;
    final launcher = widget.launcher;
    final opened = launcher == null
        ? await openUrl(url)
        : await openUrl(url, launcher: launcher);
    if (!opened && mounted) AppToast.show(context, failed);
  }

  Future<void> _saveImage(BuildContext buttonContext, String lpa) async {
    if (_saving) return;
    final failed = AppLocalizations.of(context)!.installSaveFailed;
    final origin = shareOriginOf(buttonContext);
    setState(() => _saving = true);
    try {
      await shareQrImage(lpa, origin: origin, share: widget.share);
    } catch (_) {
      if (mounted) AppToast.show(context, failed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _shareLink(BuildContext buttonContext, String url) async {
    final t = AppLocalizations.of(context)!;
    final failed = t.installShareFailed;
    try {
      await widget.share(
        ShareParams(
          text: t.installShareMessage(url),
          sharePositionOrigin: shareOriginOf(buttonContext),
        ),
      );
    } catch (_) {
      if (mounted) AppToast.show(context, failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final shadows = AppShadows.of(context);
    final children = _install.available
        ? _available(context)
        : _late
        ? _lateState(context)
        : _preparing(context);
    final shareUrl = _install.available ? _install.shareUrl : null;
    // The 48px share button reaches into the card's padding, so the title
    // keeps the place it has without the button (16px from the top, 26px
    // high, 12px above the next line).
    const reach = (AppSpacing.minTouchTarget - _titleHeight) / 2;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: shadows.l1,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: shareUrl == null
                ? const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.gutter,
                  )
                : const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.md - reach,
                    AppSpacing.xs,
                    AppSpacing.gutter - reach,
                  ),
            child: _header(context, shareUrl),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.gutter),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The title's line height (18/26).
  static const double _titleHeight = 26;

  Widget _header(BuildContext context, String? shareUrl) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final title = widget.look == InstallCardLook.compact
        ? t.installNowTitle
        : t.installTitle;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.headlineMd.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (shareUrl != null)
          Builder(
            builder: (buttonContext) => IconButton(
              onPressed: () => _shareLink(buttonContext, shareUrl),
              tooltip: t.installShareLink,
              icon: Icon(Symbols.share, size: 20, color: colors.secondary),
              constraints: const BoxConstraints.tightFor(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }

  List<Widget> _preparing(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return [
      Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: colors.cyanLight,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.installPreparingTitle,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.installPreparingSubtitle,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (widget.onInstallSteps != null) _stepsRow(context),
    ];
  }

  /// "Being prepared" went on too long: say so, with a way to reach us.
  List<Widget> _lateState(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final onContact = widget.onContactSupport;
    return [
      Semantics(
        liveRegion: true,
        container: true,
        child: Row(
          key: const ValueKey('installLate'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Symbols.schedule, size: 22, color: colors.warning),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.installLateTitle,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.installLateSubtitle,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (onContact != null)
        AppButton.secondary(
          key: const ValueKey('installLateContact'),
          label: t.whatsappContactUs,
          expand: true,
          onPressed: onContact,
        ),
      if (widget.onInstallSteps != null) _stepsRow(context),
    ];
  }

  List<Widget> _available(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final look = widget.look;
    final quickUrl = _quickInstallUrl(context);
    final lpa = _install.lpa;
    final compact = look == InstallCardLook.compact;
    final showQr = !compact || _qrOpen || quickUrl == null;

    return [
      if (compact)
        Text(
          t.installNowSubtitle,
          style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
        ),
      if (look == InstallCardLook.installed) _installedLine(context),
      if (!compact && widget.whatsappPhone != null) _deliveredLine(context),
      if (quickUrl != null) ...[
        look == InstallCardLook.installed
            ? AppButton.secondary(
                label: t.installQuick,
                leadingIcon: Symbols.bolt,
                expand: true,
                onPressed: () => _quickInstall(quickUrl),
              )
            : AppButton.primary(
                label: t.installQuick,
                leadingIcon: Symbols.bolt,
                expand: true,
                onPressed: () => _quickInstall(quickUrl),
              ),
        _hint(
          context,
          compact ? t.installQuickHintCompact : t.installQuickHint,
        ),
      ],
      if (compact && !showQr)
        AppButton.secondary(
          label: t.installShowQr,
          expand: true,
          onPressed: () => setState(() => _qrOpen = true),
        ),
      if (showQr) ...[
        if (quickUrl != null) _orScan(context),
        Center(
          child: QrView(
            lpa: lpa,
            qrImageUrl: _install.qrImageUrl,
            size: look == InstallCardLook.installed ? 160 : 180,
          ),
        ),
        if (look != InstallCardLook.installed)
          Text(
            t.installScanHint,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        if (look == InstallCardLook.installed) _reinstallNote(context),
        if (lpa != null)
          Center(
            child: Builder(
              builder: (buttonContext) => AppButton.secondaryCompact(
                label: t.installSaveImage,
                leadingIcon: Symbols.download,
                loading: _saving,
                loadingLabel: t.installSaveImage,
                onPressed: () => _saveImage(buttonContext, lpa),
              ),
            ),
          ),
      ],
      if (widget.onInstallSteps != null) _stepsRow(context),
    ];
  }

  Widget _installedLine(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Row(
      children: [
        Icon(Symbols.check_circle, fill: 1, size: 20, color: colors.success),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            t.installInstalled,
            style: AppTextStyles.labelLg.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _deliveredLine(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final phone =
        '+${JordanPhone.callingCode} ${JordanPhone.format(widget.whatsappPhone!)}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: WhatsAppLogo(size: 16, color: colors.whatsapp),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: t.installDelivered),
                const TextSpan(text: ' '),
                // An LTR isolate so "+962" keeps its plus sign in front, with
                // no-break spaces so the number never wraps in the middle.
                TextSpan(text: ltrIsolate(phone.replaceAll(' ', '\u00A0'))),
              ],
            ),
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        ),
      ],
    );
  }

  Widget _hint(BuildContext context, String text) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Symbols.info, size: 15, color: colors.textMuted),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelMd.copyWith(
              color: colors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _orScan(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: colors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Text(
            t.installOrScan,
            style: AppTextStyles.labelMd.copyWith(color: colors.textMuted),
          ),
        ),
        Expanded(child: Container(height: 1, color: colors.border)),
      ],
    );
  }

  Widget _reinstallNote(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.warningSurface,
        borderRadius: AppRadius.rMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info, size: 18, color: colors.warningText),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              t.installReinstallNote,
              style: AppTextStyles.labelMd.copyWith(color: colors.warningText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepsRow(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      label: '${t.installSteps}. ${t.installStepsSubtitle}',
      excludeSemantics: true,
      child: Material(
        color: colors.cyanTint,
        borderRadius: AppRadius.rMd,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onInstallSteps,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Symbols.menu_book,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.installSteps,
                          style: AppTextStyles.labelLg.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          t.installStepsSubtitle,
                          style: AppTextStyles.labelMd.copyWith(
                            color: colors.textMuted,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Mirrors itself (`matchTextDirection`): left in Arabic,
                  // right in English.
                  Icon(Symbols.chevron_right, size: 20, color: colors.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
