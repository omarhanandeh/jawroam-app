// The compat banner as the Store and package pages show it (01, 02, 03):
// the [CompatBanner] for [compatStateProvider], opening `/device-check`.
//
// The device check is a web view of `app-config.links.devices_url` (T-1.13).
// Without that URL there's nothing to open, so the banner has no "Check"
// link and isn't tappable.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/config/app_config_provider.dart';
import '../../../../core/widgets/compat_banner.dart';
import '../../domain/compat_state.dart';

class DeviceCompatBanner extends ConsumerWidget {
  const DeviceCompatBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(compatStateProvider);
    final devicesUrl = ref.watch(
      remoteAppConfigProvider.select((config) => config.links.devicesUrl),
    );
    return CompatBanner(
      variant: switch (state.status) {
        CompatStatus.supported => CompatBannerVariant.supported,
        CompatStatus.unknown => CompatBannerVariant.unknown,
        CompatStatus.unsupported => CompatBannerVariant.unsupported,
      },
      deviceName: state.deviceName,
      onCheck: devicesUrl == null
          ? null
          : () => context.push(AppRoutes.deviceCheck),
    );
  }
}
