// The WhatsApp support card (PLAN §3).
//
// - Full card, from Stitch 11.6: green-tinted, a white circle with the logo,
//   title and subtitle, then a full-width green "ابدأ المحادثة" button.
// - Compact row, from Stitch 11.1.1: grey, title and subtitle on the start
//   side and a small green "تواصل معنا" button on the end side.
// - Help row, from Stitch 10.2 and 10.3: "محتاج مساعدة؟" next to a small
//   logo circle and "تواصل معنا" on the end side. On 10.2 it's a grey pill
//   with a white button; on 10.3 ([raised]) a white card with a text link.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/launchers.dart';
import 'app_button.dart';
import 'whatsapp_fab.dart';

/// A card that opens WhatsApp support with [message] prefilled (for example
/// the order number). Renders nothing when the support URL is missing.
class WhatsAppSupportCard extends ConsumerWidget {
  /// The 11.6 card. [title], [subtitle] and [actionLabel] default to
  /// "تواصل معنا على واتساب", "فريقنا جاهز يساعدك 24/7" and "ابدأ المحادثة".
  const WhatsAppSupportCard({
    super.key,
    this.title,
    this.subtitle,
    this.actionLabel,
    this.message,
    this.launcher,
  }) : _kind = _Kind.card,
       raised = false;

  /// The 11.1.1 row ("عندك مشكلة بهالطلب؟"). The screen gives [title] and
  /// [subtitle]; [actionLabel] defaults to "تواصل معنا".
  const WhatsAppSupportCard.compact({
    super.key,
    required String this.title,
    this.subtitle,
    this.actionLabel,
    this.message,
    this.launcher,
  }) : _kind = _Kind.compact,
       raised = false;

  /// The 10.2 / 10.3 help row: "محتاج مساعدة؟", "فريقنا متاح 24/7 على
  /// واتساب" and "تواصل معنا". [raised] gives 10.3's white card.
  const WhatsAppSupportCard.help({
    super.key,
    this.message,
    this.launcher,
    this.raised = false,
  }) : _kind = _Kind.help,
       title = null,
       subtitle = null,
       actionLabel = null;

  final String? title;
  final String? subtitle;
  final String? actionLabel;
  final String? message;
  final _Kind _kind;

  /// For [WhatsAppSupportCard.help]: 10.3's white card instead of 10.2's
  /// grey pill.
  final bool raised;

  /// For tests; defaults to `url_launcher`.
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = supportWhatsAppUrl(ref);
    if (url == null) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    void open() => openSupportChat(
      context,
      url: url,
      message: message,
      launcher: launcher,
    );

    if (_kind == _Kind.help) {
      return _HelpRow(raised: raised, onPressed: open);
    }

    if (_kind == _Kind.compact) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surfaceLow,
          borderRadius: AppRadius.rLg,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title!,
                    style: AppTextStyles.labelLg.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            _CompactWhatsAppButton(
              label: actionLabel ?? t.whatsappContactUs,
              onPressed: open,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.successSurface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                key: const ValueKey('whatsappLogoCircle'),
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                  boxShadow: AppShadows.of(context).l1,
                ),
                child: WhatsAppLogo(color: colors.whatsapp),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title ?? t.whatsappCardTitle,
                      style: AppTextStyles.headlineMd.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle ?? t.whatsappCardSubtitle,
                      style: AppTextStyles.bodyMd.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton.whatsapp(
            label: actionLabel ?? t.whatsappCardAction,
            expand: true,
            onPressed: open,
          ),
        ],
      ),
    );
  }
}

enum _Kind { card, compact, help }

/// The help row of 10.2 (grey pill, white 32px button) and 10.3 ([raised]:
/// white card, `secondary` text link, the whole card tappable).
class _HelpRow extends StatelessWidget {
  const _HelpRow({required this.raised, required this.onPressed});

  final bool raised;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final circle = raised ? 36.0 : 32.0;
    final row = Row(
      children: [
        Container(
          key: const ValueKey('whatsappHelpCircle'),
          width: circle,
          height: circle,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.whatsapp.withValues(alpha: raised ? 0.15 : 0.1),
          ),
          child: WhatsAppLogo(size: raised ? 20 : 18, color: colors.whatsapp),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.whatsappHelpTitle,
                style: (raised ? AppTextStyles.labelLg : AppTextStyles.labelMd)
                    .copyWith(color: colors.textPrimary),
              ),
              Text(
                t.whatsappHelpSubtitle,
                style: AppTextStyles.labelSm.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (raised)
          Text(
            t.whatsappContactUs,
            style: AppTextStyles.labelMd.copyWith(color: colors.secondary),
          )
        else
          _HelpButton(label: t.whatsappContactUs, onPressed: onPressed),
      ],
    );

    if (!raised) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: colors.surfaceLow,
          borderRadius: AppRadius.rLg,
        ),
        child: row,
      );
    }
    return Semantics(
      button: true,
      // The colour sits in the Ink with the shadow, so the shadow is drawn
      // under it rather than over the Material's fill.
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rLg,
            boxShadow: AppShadows.of(context).l1,
          ),
          child: InkWell(
            borderRadius: AppRadius.rLg,
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 12,
              ),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// 10.2's white 32px "تواصل معنا" pill, with a 48px tap target.
class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1,
            child: Container(
              key: const ValueKey('whatsappHelpButton'),
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.rFull,
                boxShadow: AppShadows.of(context).l1,
              ),
              // The frame sets only the font family here, so the label
              // takes the body size (14px).
              child: Text(
                label,
                style: AppTextStyles.bodyMd.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 40px green button of the compact row, with a 16px logo and a 48px
/// tap target.
class _CompactWhatsAppButton extends StatelessWidget {
  const _CompactWhatsAppButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1,
            child: Material(
              color: colors.whatsapp,
              borderRadius: AppRadius.rLg,
              child: InkWell(
                borderRadius: AppRadius.rLg,
                onTap: onPressed,
                child: Container(
                  key: const ValueKey('whatsappCompactButton'),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WhatsAppLogo(size: 16, color: colors.surface),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: AppTextStyles.labelMd.copyWith(
                          color: colors.surface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
