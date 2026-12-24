// The compat banner as the Store and package pages show it (01, 02, 03):
// the [CompatBanner] for [compatStateProvider] (this phone's check, run in
// the background at launch). Every state opens the device check (09).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/compat_banner.dart';
import '../../domain/compat_state.dart';

class DeviceCompatBanner extends ConsumerWidget {
  const DeviceCompatBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(compatStateProvider);
    return CompatBanner(
      variant: switch (state.status) {
        CompatStatus.supported => CompatBannerVariant.supported,
        CompatStatus.varies => CompatBannerVariant.varies,
        CompatStatus.unknown => CompatBannerVariant.unknown,
        CompatStatus.unsupported => CompatBannerVariant.unsupported,
      },
      deviceName: state.deviceName,
      onCheck: () => context.push(AppRoutes.deviceCheck),
    );
  }
}
