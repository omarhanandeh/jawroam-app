// Update required (no Stitch frame; PLAN §1.2: "uses ResultScreen, links to
// store_urls"). Shown when this version is below `min_app_version`, or after
// any 426 `update_required`. The router keeps the app here until it's
// updated, so there's no close button.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/app_config_provider.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/utils/launchers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/result_screen.dart';
import '../../../l10n/app_localizations.dart';

class UpdateRequiredPage extends ConsumerStatefulWidget {
  const UpdateRequiredPage({super.key, this.launcher});

  /// Opens the store page; `launchUrl` by default. Tests pass their own.
  final UriLauncher? launcher;

  @override
  ConsumerState<UpdateRequiredPage> createState() => _UpdateRequiredPageState();
}

class _UpdateRequiredPageState extends ConsumerState<UpdateRequiredPage> {
  @override
  void initState() {
    super.initState();
    // A 426 can arrive while the app still has the default config (for
    // example when /app-config failed at Splash), which has no store URLs:
    // ask again now; the config keeps retrying until it loads, and the
    // button appears then.
    final client = ref.read(clientInfoProvider);
    if (ref.read(remoteAppConfigProvider).storeUrlFor(client.platform) ==
        null) {
      ref.read(remoteAppConfigProvider.notifier).load();
    }
  }

  Future<void> _openStore(String url) async {
    final launcher = widget.launcher;
    final opened = launcher == null
        ? await openUrl(url)
        : await openUrl(url, launcher: launcher);
    if (!opened && mounted) {
      AppToast.show(
        context,
        AppLocalizations.of(context)!.updateRequiredStoreFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final platform = ref.watch(clientInfoProvider).platform;
    final storeUrl = ref.watch(
      remoteAppConfigProvider.select((c) => c.storeUrlFor(platform)),
    );

    return PopScope(
      canPop: false,
      child: ResultScreen(
        tone: ResultTone.pending,
        icon: Symbols.system_update,
        title: t.updateRequiredTitle,
        subtitle: t.updateRequiredSubtitle,
        // Hidden while there's no store URL (the config is reloading).
        footer: storeUrl == null
            ? null
            : AppButton.primary(
                label: t.updateRequiredAction,
                leadingIcon: Symbols.download,
                expand: true,
                onPressed: () => _openStore(storeUrl),
              ),
      ),
    );
  }
}
