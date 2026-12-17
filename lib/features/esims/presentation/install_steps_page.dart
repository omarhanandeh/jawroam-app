// Install steps (TASKS T-4.4) at `/install-steps?platform=`: the guides of
// `GET /tutorials?platform=&stage=install` (API.md §3.5), opened from the
// "خطوات التثبيت" row of the install card (11.1.1b) and from the iPhone /
// Android tiles on Help (11.6).
//
// There's no Stitch frame for this page; it's built from the shared cards
// (PLAN §0 #12). Each guide is a white card: its title, "شوف الفيديو" when
// it has a `youtube_id` (opens YouTube outside the app), and its Markdown
// body, which follows the app's direction. Under the guides, the WhatsApp
// help row. With no guides, an empty state and the WhatsApp card instead.
//
// Without `?platform=`, the guide is the phone's own (`X-Platform`).

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/network/dio_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/presentation/widgets/checkout_sections.dart'
    show CheckoutCard, CheckoutHeading;
import '../data/tutorials_repository.dart';
import '../domain/tutorial.dart';

/// The install guides for one phone, in the app's language (read again
/// when the language changes: `title` and `body` are localised by the
/// server).
final installGuidesProvider = FutureProvider.autoDispose
    .family<List<Tutorial>, TutorialPlatform>((ref, platform) {
      ref.watch(apiLanguageCodeProvider);
      return ref.watch(tutorialsRepositoryProvider).fetch(platform: platform);
    }, retry: (_, _) => null);

class InstallStepsPage extends ConsumerWidget {
  const InstallStepsPage({super.key, this.platform, this.launcher});

  /// The phone whose guides to show; this phone's when `null`.
  final TutorialPlatform? platform;

  /// Opens YouTube and WhatsApp; `url_launcher` when `null`. For tests.
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final phone =
        platform ??
        TutorialPlatform.forDevice(ref.watch(clientInfoProvider).platform);
    final provider = installGuidesProvider(phone);
    final result = ref.watch(provider);
    final guides = result.value;

    final Widget body;
    if (guides != null) {
      body = RefreshIndicator(
        onRefresh: () async {
          try {
            final _ = await ref.refresh(provider.future);
          } catch (_) {
            // The error view replaces the guides.
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.md,
            AppSpacing.screenMargin,
            AppSpacing.xl + AppSpacing.sm,
          ),
          children: guides.isEmpty
              ? [
                  EmptyState(
                    icon: Symbols.menu_book,
                    title: t.installStepsEmptyTitle,
                    subtitle: t.installStepsEmptySubtitle,
                  ),
                  WhatsAppSupportCard(
                    message: t.installStepsSupportMessage,
                    launcher: launcher,
                  ),
                ]
              : [
                  for (final guide in guides) ...[
                    TutorialCard(
                      key: ValueKey('tutorial-${guide.id}'),
                      tutorial: guide,
                      launcher: launcher,
                    ),
                    const SizedBox(height: AppSpacing.gutter),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  WhatsAppSupportCard.help(
                    message: t.installStepsSupportMessage,
                    launcher: launcher,
                  ),
                ],
        ),
      );
    } else if (result.hasError && !result.isLoading) {
      body = SingleChildScrollView(
        child: ErrorView(
          error: result.error,
          onRetry: () => ref.invalidate(provider),
        ),
      );
    } else {
      body = const SkeletonList(card: true, count: 2);
    }

    return Scaffold(
      appBar: AppTopBar(title: t.installSteps),
      body: body,
    );
  }
}

/// One guide: title, the video button, and the Markdown body.
class TutorialCard extends StatelessWidget {
  const TutorialCard({super.key, required this.tutorial, this.launcher});

  final Tutorial tutorial;
  final UriLauncher? launcher;

  Future<void> _openVideo(BuildContext context, Uri url) async {
    final t = AppLocalizations.of(context)!;
    final opened = launcher == null
        ? await openUrl(url.toString())
        : await openUrl(url.toString(), launcher: launcher!);
    if (!opened && context.mounted) AppToast.show(context, t.linkOpenFailed);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final video = tutorial.youtubeUrl;
    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckoutHeading(tutorial.title),
          if (video != null) ...[
            const SizedBox(height: AppSpacing.gutter),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondaryCompact(
                label: t.installStepsWatchVideo,
                leadingIcon: Symbols.play_circle,
                onPressed: () => _openVideo(context, video),
              ),
            ),
          ],
          if (tutorial.body.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.gutter),
            TutorialMarkdown(data: tutorial.body, launcher: launcher),
          ],
        ],
      ),
    );
  }
}

/// A guide's Markdown in the app's type: 14/400 `textBody` paragraphs and
/// lists, 16/700 `textPrimary` headings, `secondary` links (opened outside
/// the app). Text, bullets and numbers follow the ambient direction.
class TutorialMarkdown extends StatelessWidget {
  const TutorialMarkdown({super.key, required this.data, this.launcher});

  final String data;
  final UriLauncher? launcher;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final body = AppTextStyles.bodyMd.copyWith(
      color: colors.textBody,
      height: 22 / 14,
    );
    final heading = AppTextStyles.labelLg.copyWith(
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    final sheet = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: body,
      listBullet: body,
      strong: const TextStyle(fontWeight: FontWeight.w700),
      a: TextStyle(color: colors.secondary, fontWeight: FontWeight.w600),
      h1: heading.copyWith(fontSize: 18, height: 26 / 18),
      h2: heading,
      h3: heading.copyWith(fontSize: 14, height: 20 / 14),
      h1Padding: const EdgeInsets.only(top: AppSpacing.sm),
      h2Padding: const EdgeInsets.only(top: AppSpacing.sm),
      h3Padding: const EdgeInsets.only(top: AppSpacing.xs),
      blockSpacing: AppSpacing.sm,
      listIndent: 20,
      blockquoteDecoration: BoxDecoration(
        color: colors.cyanTint,
        borderRadius: AppRadius.rMd,
      ),
    );
    return MarkdownBody(
      data: data,
      styleSheet: sheet,
      softLineBreak: true,
      onTapLink: (_, href, _) {
        if (href == null) return;
        if (launcher == null) {
          openUrl(href);
        } else {
          openUrl(href, launcher: launcher!);
        }
      },
    );
  }
}
