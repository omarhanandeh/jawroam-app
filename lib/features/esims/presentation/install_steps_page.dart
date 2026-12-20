// Install steps (TASKS T-4.4) at `/install-steps?platform=`: the guides of
// `GET /tutorials?platform=&stage=install&brand=&phone_language=` (API.md
// §3.5), opened from the "خطوات التثبيت" row of the install card (11.1.1b)
// and from the iPhone / Android tiles on Help (11.6).
//
// There's no Stitch frame for this page; it's built from the shared cards
// (PLAN §0 #12). On Android, the brand chips come first ("شو نوع جهازك؟",
// one `PillChip` per `brands` entry, the duration-pill style of 02, then
// "جهازي مش موجود"); iOS has no chips. Each guide is a white card: its
// title, "شوف الفيديو" when it has a `youtube_id` (opens YouTube outside the
// app), and its Markdown body, which follows the app's direction. Images in
// the body fit the card's width and open full screen with pinch to zoom.
// Under the guides, the WhatsApp help row. With no guides, an empty state
// and the WhatsApp card instead.
//
// Without `?platform=`, the guide is the phone's own (`X-Platform`).

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/locale/phone_language.dart';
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
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/whatsapp_support_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../checkout/presentation/widgets/checkout_sections.dart'
    show CheckoutCard, CheckoutHeading;
import '../data/tutorials_repository.dart';
import '../domain/tutorial.dart';

/// A brand chip the user tapped: [slug] is the brand, or `null` for
/// "جهازي مش موجود" (no brand).
class InstallBrandChoice {
  const InstallBrandChoice(this.slug);

  final String? slug;
}

/// The user's brand choice for this app session; `null` until they tap a
/// chip, when the phone's manufacturer picks the brand instead. Kept while
/// the app runs (not saved).
class InstallBrandNotifier extends Notifier<InstallBrandChoice?> {
  @override
  InstallBrandChoice? build() => null;

  /// Remembers [slug] (`null`: not listed).
  void choose(String? slug) => state = InstallBrandChoice(slug);
}

final installBrandChoiceProvider =
    NotifierProvider<InstallBrandNotifier, InstallBrandChoice?>(
      InstallBrandNotifier.new,
    );

/// The Android `brands` last received this session, so the phone's own
/// brand can be asked for in the first request. Only [installGuidesProvider]
/// reads and writes it; nothing watches it.
class _KnownBrandsNotifier extends Notifier<List<DeviceBrand>?> {
  @override
  List<DeviceBrand>? build() => null;

  void remember(List<DeviceBrand> brands) => state = brands;
}

final _knownBrandsProvider =
    NotifierProvider<_KnownBrandsNotifier, List<DeviceBrand>?>(
      _KnownBrandsNotifier.new,
    );

/// The page's guides, the brand chips and the selected brand.
class InstallGuides {
  const InstallGuides(this.items, {this.brands = const [], this.brand});

  final List<Tutorial> items;

  /// The chips' brands; empty on iOS (no chips).
  final List<DeviceBrand> brands;

  /// The selected chip's brand; `null` selects "جهازي مش موجود".
  final DeviceBrand? brand;
}

/// The install guides for one phone, in the app's language (read again
/// when the language changes: `title` and `body` are localised by the
/// server), for the phone's own language (`phone_language`).
///
/// On Android the brand is the user's [installBrandChoiceProvider], or
/// else the brand in `brands` that matches the phone's manufacturer
/// ([DeviceBrand.slugForManufacturer]), or none. Before `brands` is known,
/// the guides are asked for without a brand, then again with the matched
/// brand.
final installGuidesProvider = FutureProvider.autoDispose
    .family<InstallGuides, TutorialPlatform>((ref, platform) async {
      ref.watch(apiLanguageCodeProvider);
      final phoneLanguage = ref.watch(phoneLanguageProvider);
      final repository = ref.watch(tutorialsRepositoryProvider);
      Future<TutorialList> fetch(String? brand) => repository.fetch(
        platform: platform,
        brand: brand,
        phoneLanguage: phoneLanguage,
      );

      if (platform != TutorialPlatform.android) {
        return InstallGuides((await fetch(null)).items);
      }

      final choice = ref.watch(installBrandChoiceProvider);
      final String? wanted;
      TutorialList? list;
      if (choice != null) {
        wanted = choice.slug;
      } else {
        final own = DeviceBrand.slugForManufacturer(
          ref.read(clientInfoProvider).manufacturer,
        );
        var known = ref.read(_knownBrandsProvider);
        if (known == null && own != null) {
          list = await fetch(null);
          known = list.brands;
        }
        wanted = DeviceBrand.find(known ?? const [], own)?.slug;
        if (wanted != null) list = null;
      }
      list ??= await fetch(wanted);
      ref.read(_knownBrandsProvider.notifier).remember(list.brands);
      return InstallGuides(
        list.items,
        brands: list.brands,
        brand: DeviceBrand.find(list.brands, wanted),
      );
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
    final data = result.value;
    final choice = ref.watch(installBrandChoiceProvider);

    final Widget body;
    if (data != null) {
      final guides = data.items;
      // A tapped chip stays selected while its guides load, and when they
      // fail (the error view then replaces the guides).
      final reloading = result.isReloading;
      final failed = result.hasError && !result.isLoading;
      final selected = choice != null && (reloading || failed)
          ? choice.slug
          : data.brand?.slug;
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
          children: [
            if (data.brands.isNotEmpty) ...[
              BrandChips(
                brands: data.brands,
                selected: selected,
                onChanged: (slug) =>
                    ref.read(installBrandChoiceProvider.notifier).choose(slug),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (reloading)
              Semantics(
                label: t.loadingLabel,
                liveRegion: true,
                excludeSemantics: true,
                child: const Column(
                  children: [
                    SkeletonCard(),
                    SizedBox(height: AppSpacing.gutter),
                    SkeletonCard(),
                  ],
                ),
              )
            else if (failed)
              ErrorView(
                error: result.error,
                onRetry: () => ref.invalidate(provider),
              )
            else if (guides.isEmpty) ...[
              EmptyState(
                icon: Symbols.menu_book,
                title: t.installStepsEmptyTitle,
                subtitle: t.installStepsEmptySubtitle,
              ),
              WhatsAppSupportCard(
                message: t.installStepsSupportMessage,
                launcher: launcher,
              ),
            ] else ...[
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
/// the app). Text, bullets and numbers follow the ambient direction. Images
/// are [TutorialImage]s.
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
      imageBuilder: (uri, title, alt) => TutorialImage(uri: uri, alt: alt),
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

/// The brand picker (Android): "شو نوع جهازك؟", then one [PillChip] per
/// brand in the server's order and "جهازي مش موجود" last. They wrap onto
/// more lines, 8px apart, and follow the ambient direction.
class BrandChips extends StatelessWidget {
  const BrandChips({
    super.key,
    required this.brands,
    required this.selected,
    required this.onChanged,
  });

  final List<DeviceBrand> brands;

  /// The selected brand's slug; `null` selects "جهازي مش موجود".
  final String? selected;

  /// Called with the tapped brand's slug, or `null` for "not listed".
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final listed = DeviceBrand.find(brands, selected) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.installStepsBrandTitle,
            style: AppTextStyles.labelLg.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final brand in brands)
              PillChip(
                key: ValueKey('brand-${brand.slug}'),
                label: brand.name,
                selected: listed && brand.slug == selected,
                onTap: () => onChanged(brand.slug),
              ),
            PillChip(
              key: const ValueKey('brand-none'),
              label: t.installStepsBrandNotListed,
              selected: !listed,
              onTap: () => onChanged(null),
            ),
          ],
        ),
      ],
    );
  }
}

/// Loads a guide image. Tests replace it to draw without the network.
@visibleForTesting
ImageProvider Function(String url) tutorialImageProvider =
    CachedNetworkImageProvider.new;

/// An image in a guide's Markdown: as wide as the card, at its own aspect
/// ratio, with rounded `rMd` corners. While it loads, a 16:9 grey box with
/// an image icon; when it fails, the same box saying so, which loads it
/// again when tapped. Tapping the loaded image opens [TutorialImageViewer].
class TutorialImage extends StatefulWidget {
  const TutorialImage({super.key, required this.uri, this.alt});

  final Uri uri;

  /// The Markdown alt text, read by screen readers.
  final String? alt;

  @override
  State<TutorialImage> createState() => _TutorialImageState();
}

class _TutorialImageState extends State<TutorialImage> {
  /// Bumped on retry, so the [Image] starts loading again.
  int _attempt = 0;

  bool get _supported =>
      widget.uri.isScheme('https') || widget.uri.isScheme('http');

  ImageProvider get _image => tutorialImageProvider(widget.uri.toString());

  void _retry() {
    _image.evict();
    setState(() => _attempt++);
  }

  void _open() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, _, _) =>
            TutorialImageViewer(image: _image, alt: widget.alt),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final alt = widget.alt?.trim();
    final label = alt == null || alt.isEmpty ? t.installStepsImage : alt;
    if (!_supported) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: _ImagePlaceholder.error(label: label),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Image(
        key: ValueKey(_attempt),
        image: _image,
        width: double.infinity,
        fit: BoxFit.fitWidth,
        // Only a loaded image opens full screen.
        frameBuilder: (context, child, frame, synchronous) {
          if (frame == null && !synchronous) {
            return _ImagePlaceholder.loading(label: label);
          }
          // Its own node, so it isn't read as part of the guide's title.
          return Semantics(
            container: true,
            image: true,
            button: true,
            label: label,
            hint: t.installStepsImageZoomHint,
            onTap: _open,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: _open,
              child: ClipRRect(borderRadius: AppRadius.rMd, child: child),
            ),
          );
        },
        errorBuilder: (context, error, stack) =>
            _ImagePlaceholder.error(label: label, onRetry: _retry),
      ),
    );
  }
}

/// The 16:9 `surfaceContainer` box shown while an image loads or after it
/// fails.
class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder.loading({required this.label})
    : failed = false,
      onRetry = null;

  const _ImagePlaceholder.error({required this.label, this.onRetry})
    : failed = true;

  final bool failed;
  final String label;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final muted = AppTextStyles.bodyMd.copyWith(color: colors.textMuted);
    Widget box = AspectRatio(
      aspectRatio: 16 / 9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: AppRadius.rMd,
        ),
        child: Center(
          child: failed
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Symbols.broken_image,
                        size: 32,
                        color: colors.textMuted,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        t.installStepsImageError,
                        textAlign: TextAlign.center,
                        style: muted.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (onRetry != null)
                        Text(
                          t.installStepsImageRetry,
                          textAlign: TextAlign.center,
                          style: muted.copyWith(fontSize: 12),
                        ),
                    ],
                  ),
                )
              : Icon(Symbols.image, size: 32, color: colors.textMuted),
        ),
      ),
    );
    final retry = onRetry;
    if (!failed) {
      box = Semantics(
        container: true,
        image: true,
        label: '$label. ${t.loadingLabel}',
        excludeSemantics: true,
        child: box,
      );
    } else if (retry != null) {
      box = Semantics(
        container: true,
        button: true,
        label: '$label. ${t.installStepsImageError}',
        hint: t.installStepsImageRetry,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: retry,
          behavior: HitTestBehavior.opaque,
          child: box,
        ),
      );
    }
    return box;
  }
}

/// A guide image full screen on black: pinch or double-tap to zoom (up to
/// 4×), drag to pan, and a close button at the top start corner.
class TutorialImageViewer extends StatefulWidget {
  const TutorialImageViewer({super.key, required this.image, this.alt});

  final ImageProvider image;
  final String? alt;

  @override
  State<TutorialImageViewer> createState() => _TutorialImageViewerState();
}

class _TutorialImageViewerState extends State<TutorialImageViewer> {
  static const double _maxScale = 4;
  static const double _doubleTapScale = 2.5;

  final _controller = TransformationController();
  TapDownDetails? _doubleTap;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_controller.value.getMaxScaleOnAxis() > 1) {
      _controller.value = Matrix4.identity();
      return;
    }
    final at = _doubleTap?.localPosition ?? Offset.zero;
    _controller.value = Matrix4.identity()
      ..translateByDouble(
        -at.dx * (_doubleTapScale - 1),
        -at.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final alt = widget.alt?.trim();
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (details) => _doubleTap = details,
              onDoubleTap: _toggleZoom,
              child: InteractiveViewer(
                transformationController: _controller,
                maxScale: _maxScale,
                child: Center(
                  child: Image(
                    image: widget.image,
                    fit: BoxFit.contain,
                    semanticLabel: alt == null || alt.isEmpty
                        ? t.installStepsImage
                        : alt,
                    errorBuilder: (context, error, stack) => Icon(
                      Symbols.broken_image,
                      size: 48,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 0,
            start: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: IconButton(
                  tooltip: t.installStepsImageClose,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.5),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.square(AppSpacing.minTouchTarget),
                  ),
                  icon: const Icon(Symbols.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
