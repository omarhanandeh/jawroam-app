// The floating WhatsApp button (PLAN §3), from Stitch 01, 01.1 and 11.1: a
// 48px green circle with the L3 shadow. It shows the WhatsApp logo (PLAN
// §2.6), not the `chat` glyph the frames use.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../l10n/app_localizations.dart';
import '../config/app_config_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../utils/launchers.dart';
import 'app_toast.dart';

/// The WhatsApp logo from `assets/icons/whatsapp.svg`, in [color].
class WhatsAppLogo extends StatelessWidget {
  const WhatsAppLogo({super.key, this.size = 24, required this.color});

  static const String asset = 'assets/icons/whatsapp.svg';

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}

/// `support.whatsapp_url` from app-config, or `null` when it's missing or
/// not a valid URL. WhatsApp entry points hide themselves when it's `null`.
String? supportWhatsAppUrl(WidgetRef ref) {
  final url = ref.watch(
    remoteAppConfigProvider.select((c) => c.support.whatsappUrl),
  );
  return whatsappUri(url) == null ? null : url;
}

/// Opens WhatsApp at [url] with [message] prefilled. Shows a toast when it
/// can't be opened.
Future<void> openSupportChat(
  BuildContext context, {
  required String url,
  String? message,
  UriLauncher? launcher,
}) async {
  final failedText = AppLocalizations.of(context)!.whatsappOpenFailed;
  final opened = launcher == null
      ? await openWhatsApp(url, message: message)
      : await openWhatsApp(url, message: message, launcher: launcher);
  if (!opened && context.mounted) AppToast.show(context, failedText);
}

/// The floating WhatsApp button. Put it in `Scaffold.floatingActionButton`
/// (the default `endFloat` puts it bottom left in Arabic, as in Stitch).
///
/// [message] is prefilled in the chat, for example with an order number.
/// Renders nothing when the support URL is missing.
class WhatsAppFab extends ConsumerWidget {
  const WhatsAppFab({super.key, this.message, this.launcher});

  final String? message;

  /// For tests; defaults to `url_launcher`.
  final UriLauncher? launcher;

  static const double size = 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = supportWhatsAppUrl(ref);
    if (url == null) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final label = AppLocalizations.of(context)!.whatsappFabLabel;

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: AppShadows.of(context).l3,
          ),
          child: Material(
            color: colors.whatsapp,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openSupportChat(
                context,
                url: url,
                message: message,
                launcher: launcher,
              ),
              child: SizedBox.square(
                dimension: size,
                child: Center(child: WhatsAppLogo(color: colors.surface)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
