// Circular flags (PLAN §3 `FlagAvatar`): a flag image from `flag_url`, the
// country's emoji flag when there's no image, or an icon for regions and
// global (which have no flag). Plus `FlagStack`, the overlapping row of small
// flags with a "+29" count (Stitch 03, covered countries).

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// The sizes the designs use.
abstract final class FlagSize {
  /// Overlapping stacks (03).
  static const double xs = 24;
  static const double sm = 28;

  /// Destination rows (01, 01.1) and the hero strip (02).
  static const double md = 32;

  /// Regional plan rows (02).
  static const double lg = 36;
}

/// Loads an SVG flag. Tests replace it to draw flags without the network.
@visibleForTesting
BytesLoader Function(String url) flagSvgLoader = SvgNetworkLoader.new;

/// A round flag, emoji flag or icon on a `surfaceContainer` circle.
///
/// What it shows, in order:
/// 1. The image at [url] (SVG or a raster image), clipped to the circle.
///    The circle stays empty while it loads.
/// 2. When [url] is missing or fails: the emoji flag of [code] (an ISO
///    3166-1 alpha-2 code such as `TR`).
/// 3. Otherwise [icon] (default `public`) in `secondary`.
class FlagAvatar extends StatelessWidget {
  const FlagAvatar({
    super.key,
    this.url,
    this.code,
    this.icon,
    this.size = FlagSize.md,
    this.ring,
  });

  final String? url;
  final String? code;
  final IconData? icon;
  final double size;

  /// The circle's outline. Defaults to a 1px `border` line so white flags
  /// stay visible; [FlagStack] uses a 2px white ring.
  final BorderSide? ring;

  /// The icon for a region, which has no flag.
  static const IconData regionIcon = Symbols.public;

  /// The icon for the global plans.
  static const IconData globalIcon = Symbols.language;

  /// The emoji flag for an ISO 3166-1 alpha-2 [code] ("TR" → 🇹🇷), or
  /// `null` when [code] isn't two letters (region codes like `EU-42`).
  static String? emojiFor(String? code) {
    final c = code?.trim().toUpperCase();
    if (c == null || !RegExp(r'^[A-Z]{2}$').hasMatch(c)) return null;
    const base = 0x1F1E6 - 0x41; // Regional indicator A minus 'A'.
    return String.fromCharCodes(c.codeUnits.map((u) => base + u));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final side = ring ?? BorderSide(color: colors.border);
    final fallback = _Fallback(code: code, icon: icon, size: size);
    final image = url?.trim();

    Widget content;
    if (image == null || image.isEmpty) {
      content = fallback;
    } else if (_isSvg(image)) {
      content = SvgPicture(
        flagSvgLoader(image),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => fallback,
      );
    } else {
      content = CachedNetworkImage(
        imageUrl: image,
        width: size,
        height: size,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 150),
        errorWidget: (context, url, error) => fallback,
      );
    }

    return Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(side),
      ),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceContainer,
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }

  static bool _isSvg(String url) {
    final path = Uri.tryParse(url)?.path ?? url;
    return path.toLowerCase().endsWith('.svg');
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.code, required this.icon, required this.size});

  final String? code;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final emoji = FlagAvatar.emojiFor(code);
    if (emoji != null) {
      return Center(
        child: Text(
          emoji,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: size * 0.62, height: 1),
        ),
      );
    }
    return Center(
      child: Icon(
        icon ?? Symbols.public,
        size: size * 0.6,
        color: AppColors.of(context).secondary,
      ),
    );
  }
}

/// One flag in a [FlagStack].
typedef FlagData = ({String? url, String? code});

/// Overlapping small flags followed by "+N" (Stitch 03: five 24px flags
/// with a 2px white ring, each 8px over the previous one, then "+29").
class FlagStack extends StatelessWidget {
  const FlagStack({
    super.key,
    required this.flags,
    this.total,
    this.maxShown = 5,
    this.size = FlagSize.xs,
  });

  final List<FlagData> flags;

  /// How many there are in all; "+N" shows `total - shown`. Defaults to
  /// `flags.length`.
  final int? total;
  final int maxShown;
  final double size;

  /// How far each flag overlaps the previous one.
  static const double overlap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final shown = flags.take(maxShown).toList();
    final more = (total ?? flags.length) - shown.length;
    final step = size - overlap;
    final width = shown.isEmpty ? 0.0 : size + step * (shown.length - 1);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          height: size,
          child: Stack(
            children: [
              for (var i = 0; i < shown.length; i++)
                PositionedDirectional(
                  start: step * i,
                  top: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colors.textPrimary.withValues(alpha: 0.05),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: FlagAvatar(
                      url: shown[i].url,
                      code: shown[i].code,
                      size: size,
                      ring: BorderSide(color: colors.surface, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (more > 0) ...[
          const SizedBox(width: 6),
          Semantics(
            label: t.flagStackMoreLabel(more),
            excludeSemantics: true,
            child: Text(
              '+$more',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 11,
                height: 16 / 11,
                fontWeight: FontWeight.w700,
                color: colors.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
