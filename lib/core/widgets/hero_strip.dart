// The destination header at the top of 02 and 03 (PLAN §3 `HeroStrip`): a
// 140px photo under a navy gradient, with the flag or region icon, the name
// in both languages, the operators (countries) or the country count
// (regions), and a row of glass chips.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import 'flag_avatar.dart';

/// Loads the hero photo. Tests replace it to draw without the network.
@visibleForTesting
ImageProvider Function(String url) heroImageProvider =
    CachedNetworkImageProvider.new;

/// The header card of a destination page.
///
/// Stitch 02 / 03:
/// - 140px high (it grows with large text), radius `rXl` (PLAN §2.4: hero
///   cards are 16; the frames draw 12), 16px padding, content centred
///   vertically with 8px between the lines.
/// - The photo from [imageUrl] under a navy (`primary`) gradient, 85% on the
///   start side, where the text is, to 30% on the end side. Without a photo,
///   or while it loads or when it fails, the card is the navy gradient.
/// - A 32px flag ([flagUrl], or the emoji flag of [flagCode]) with a white
///   25% ring. When [icon] is given (regions and global, which have no flag)
///   it shows that icon in a cyan glass circle instead.
/// - [name] 22/700 white, then [nameAlt] 13/500 white 75% on the same
///   baseline.
/// - The second line is "34 دولة بشريحة وحدة" when [countriesCount] is
///   above 0, otherwise the [operators] after a signal icon, otherwise
///   nothing.
/// - [chips] (usually [GlassChip]s) wrap onto a third line.
class HeroStrip extends StatelessWidget {
  const HeroStrip({
    super.key,
    required this.name,
    this.nameAlt,
    this.imageUrl,
    this.flagUrl,
    this.flagCode,
    this.icon,
    this.operators = const [],
    this.countriesCount,
    this.chips = const [],
  });

  /// The card's height in the designs; its minimum height here.
  static const double height = 140;

  final String name;

  /// The name in the other language (`Destination.name_alt`).
  final String? nameAlt;
  final String? imageUrl;
  final String? flagUrl;

  /// An ISO 3166-1 alpha-2 code for the emoji flag when [flagUrl] is
  /// missing.
  final String? flagCode;

  /// The region or globe icon; replaces the flag.
  final IconData? icon;

  /// Network operators, shown as "Turkcell • Vodafone" when there's no
  /// [countriesCount].
  final List<String> operators;

  /// How many countries a region or global plan covers.
  final int? countriesCount;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final white = colors.surface;
    final image = imageUrl?.trim();
    final hasImage = image != null && image.isNotEmpty;
    final count = countriesCount;
    final ops = [
      for (final o in operators)
        if (o.trim().isNotEmpty) o.trim(),
    ];
    final alt = nameAlt?.trim();

    final Widget? secondLine;
    if (count != null && count > 0) {
      secondLine = Text(
        t.heroStripCountries(t.destinationCountriesCount(count)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.labelMd.copyWith(
          color: white.withValues(alpha: 0.95),
        ),
      );
    } else if (ops.isNotEmpty) {
      final joined = ops.join(' • ');
      secondLine = Semantics(
        label: t.heroStripOperatorsLabel(joined),
        excludeSemantics: true,
        child: Row(
          children: [
            Icon(
              Symbols.signal_cellular_alt,
              size: 15,
              color: white.withValues(alpha: 0.9),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                autoIsolate(joined),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w500,
                  color: white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      secondLine = null;
    }

    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        // Min, so the card is 140px high (or taller with large text) and
        // centres its lines in that height.
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _leading(colors),
              const SizedBox(width: 10),
              Flexible(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headlineLg.copyWith(
                          height: 1.25,
                          color: white,
                        ),
                      ),
                    ),
                    if (alt != null && alt.isNotEmpty && alt != name) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        autoIsolate(alt),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          height: 18 / 13,
                          fontWeight: FontWeight.w500,
                          color: white.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (secondLine != null) ...[
            const SizedBox(height: AppSpacing.sm),
            secondLine,
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: 6, runSpacing: 6, children: chips),
          ],
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: colors.navyGradient,
        borderRadius: AppRadius.rXl,
        boxShadow: AppShadows.of(context).l1,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (hasImage) ...[
            Positioned.fill(
              child: Image(
                image: heroImageProvider(image),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, sync) => sync
                    ? child
                    : AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: child,
                      ),
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      colors.primary.withValues(alpha: 0.85),
                      colors.primary.withValues(alpha: 0.30),
                    ],
                  ),
                ),
              ),
            ),
          ],
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: height,
              minWidth: double.infinity,
            ),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _leading(AppColors colors) {
    final white = colors.surface;
    if (icon != null) {
      return Container(
        width: FlagSize.md,
        height: FlagSize.md,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.cyanLight.withValues(alpha: 0.25),
          border: Border.all(color: colors.cyanLight.withValues(alpha: 0.4)),
        ),
        child: Icon(icon, size: 18, color: colors.secondaryContainer),
      );
    }
    return FlagAvatar(
      url: flagUrl,
      code: flagCode,
      size: FlagSize.md,
      ring: BorderSide(color: white.withValues(alpha: 0.25)),
    );
  }
}
