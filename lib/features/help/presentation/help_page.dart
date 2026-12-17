// Help (11.6), from Stitch `53a8884a` "المساعدة": a back top bar with the
// EN/ع pill, the WhatsApp support card, the FAQ search, the iPhone and
// Android install-guide tiles (opening the install steps, T-4.4), the FAQ
// accordions in 4 groups, and the Terms • Privacy links.
//
// Open to guests too. Search filters questions and answers in the current
// language, ignoring case, Arabic diacritics and letter variants; groups
// with no match are hidden. The tiles' "فيديو • دقيقتين" isn't used: not
// every guide has a video and the API gives no duration, so they say
// "خطوة بخطوة".

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/language_pill.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../esims/domain/tutorial.dart' show TutorialPlatform;
import '../domain/faq_content.dart';

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  String _query = '';

  /// The open questions, by id. The first one starts open, as in Stitch.
  final Set<String> _open = {'what_is_esim'};

  void _toggle(String id) => setState(() {
    if (!_open.remove(id)) _open.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final groups = filterFaq(faqContent(t), _query);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppTopBar(
        title: t.profileMenuHelp,
        showBack: true,
        actions: const [LanguagePill()],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const WhatsAppSupportCard(),
                  const SizedBox(height: AppSpacing.xl),
                  SearchField(
                    hint: t.helpSearchHint,
                    onChanged: (query) => setState(() => _query = query),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _SectionTitle(t.helpGuidesTitle),
                  const SizedBox(height: AppSpacing.sm),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _GuideTile(
                            icon: Symbols.phone_iphone,
                            iconColor: colors.textPrimary,
                            title: t.helpGuideIphone,
                            platform: TutorialPlatform.ios,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.gutter),
                        Expanded(
                          child: _GuideTile(
                            icon: Symbols.android,
                            iconColor: colors.success,
                            title: t.helpGuideAndroid,
                            platform: TutorialPlatform.android,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _SectionTitle(t.helpFaqTitle),
                  const SizedBox(height: AppSpacing.md),
                  if (groups.isEmpty)
                    EmptyState.compact(
                      icon: Symbols.search_off,
                      title: t.helpFaqEmptyTitle,
                      subtitle: t.helpFaqEmptySubtitle,
                    ),
                  for (final group in groups) ...[
                    _FaqGroupCard(group: group, open: _open, onToggle: _toggle),
                    if (group != groups.last)
                      const SizedBox(height: AppSpacing.md),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  const _LegalLinks(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTextStyles.headlineMd.copyWith(
        color: AppColors.of(context).textPrimary,
      ),
    ),
  );
}

/// A white tile with a 40px icon box, the title and "خطوة بخطوة". Opens
/// the install steps for [platform].
class _GuideTile extends StatelessWidget {
  const _GuideTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.platform,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final TutorialPlatform platform;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rXl,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.of(context).l1,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.rXl,
          onTap: () =>
              context.push(AppRoutes.installStepsLocation(platform: platform)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.surfaceLow,
                    borderRadius: AppRadius.rLg,
                  ),
                  child: Icon(icon, size: 24, color: iconColor),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  title,
                  style: AppTextStyles.labelLg.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  t.helpGuideSubtitle,
                  style: AppTextStyles.labelMd.copyWith(
                    color: colors.textMuted,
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

/// The group's muted title, then its questions in a white card with
/// dividers.
class _FaqGroupCard extends StatelessWidget {
  const _FaqGroupCard({
    required this.group,
    required this.open,
    required this.onToggle,
  });

  final FaqGroup group;
  final Set<String> open;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            group.title,
            style: AppTextStyles.labelMd.copyWith(color: colors.textMuted),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.rXl,
            border: Border.all(color: colors.border),
            boxShadow: AppShadows.of(context).l1,
          ),
          child: ClipRRect(
            borderRadius: AppRadius.rXl,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final item in group.items) ...[
                    if (item != group.items.first)
                      Divider(height: 1, thickness: 1, color: colors.border),
                    FaqTile(
                      item: item,
                      expanded: open.contains(item.id),
                      onTap: () => onToggle(item.id),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One question: tap to show or hide its answer.
class FaqTile extends StatelessWidget {
  const FaqTile({
    super.key,
    required this.item,
    required this.expanded,
    required this.onTap,
  });

  final FaqItem item;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: expanded,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.question,
                        style: AppTextStyles.labelLg.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ExcludeSemantics(
                      child: Icon(
                        expanded ? Symbols.expand_less : Symbols.expand_more,
                        size: 24,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: AlignmentDirectional.topStart,
          child: expanded
              ? Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    14,
                  ),
                  child: Text(
                    item.answer,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// "الشروط والأحكام • سياسة الخصوصية", centred and muted.
class _LegalLinks extends StatelessWidget {
  const _LegalLinks();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final style = AppTextStyles.labelMd.copyWith(color: colors.textMuted);
    Widget link(String label, String doc) => Semantics(
      link: true,
      child: InkWell(
        borderRadius: AppRadius.rMd,
        onTap: () => context.push(AppRoutes.legal(doc)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(widthFactor: 1, child: Text(label, style: style)),
          ),
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: link(t.legalTermsTitle, 'terms')),
        ExcludeSemantics(child: Text(' • ', style: style)),
        Flexible(child: link(t.legalPrivacy, 'privacy')),
      ],
    );
  }
}
