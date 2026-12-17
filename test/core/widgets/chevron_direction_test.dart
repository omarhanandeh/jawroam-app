// The chevrons point to the end side: left in Arabic, right in English.
//
// Material Symbols' chevrons have `matchTextDirection`, so `Icon` already
// mirrors them in RTL. A widget that also swaps `chevron_right` for
// `chevron_left` in RTL flips them twice, and they point the wrong way. This
// reads what is drawn: the glyph, and whether `Icon` wrapped it in a
// mirroring `Transform`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/compat_banner.dart';
import 'package:jawroam_app/core/widgets/destination_row.dart';
import 'package:jawroam_app/core/widgets/device_compat_row.dart';
import 'package:jawroam_app/core/widgets/install_card.dart';
import 'package:jawroam_app/core/widgets/menu_tile.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:jawroam_app/features/packages/domain/destination_details.dart';
import 'package:jawroam_app/features/packages/presentation/widgets/covered_countries_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/widget_test_app.dart';

enum _Points { left, right }

/// Where each chevron under [root] points on screen.
List<_Points> _chevrons(WidgetTester tester, Finder root) {
  final icons = find.descendant(of: root, matching: find.byType(Icon));
  final result = <_Points>[];
  for (final element in icons.evaluate()) {
    final icon = (element.widget as Icon).icon;
    final bool glyphLeft;
    if (icon == Symbols.chevron_left) {
      glyphLeft = true;
    } else if (icon == Symbols.chevron_right) {
      glyphLeft = false;
    } else {
      continue;
    }
    final mirrored = find
        .descendant(
          of: find.byWidget(element.widget),
          matching: find.byWidgetPredicate(
            (w) => w is Transform && w.transform.storage[0] < 0,
          ),
        )
        .evaluate()
        .isNotEmpty;
    result.add(glyphLeft != mirrored ? _Points.left : _Points.right);
  }
  return result;
}

final _install = EsimInstall.fromJson({
  'available': true,
  'lpa': 'LPA:1\$smdp.example.com\$ABC123',
  'ios_install_url': 'https://esimsetup.apple.com/esim_qrcode_provisioning',
  'android_install_url': 'https://esimsetup.android.com/esim_qrcode',
  'qr_image_url': null,
  'share_url': 'https://jawroam.com/i/1',
});

final Map<String, Widget Function()> _widgets = {
  'DestinationRow': () => DestinationRow(
    leading: const SizedBox(width: 32, height: 32),
    name: 'Turkey',
    onTap: () {},
  ),
  'CompatBanner': () =>
      CompatBanner(variant: CompatBannerVariant.unknown, onCheck: () {}),
  'DeviceCompatRow': () =>
      DeviceCompatRow(variant: CompatBannerVariant.unknown, onCheck: () {}),
  'InstallCard (install steps row)': () => SingleChildScrollView(
    child: InstallCard(
      install: _install,
      platform: TargetPlatform.android,
      onInstallSteps: () {},
    ),
  ),
  'CoveredCountriesButton': () => const CoveredCountriesButton(
    countries: [CoveredCountry(code: 'FR', name: 'France', flagUrl: null)],
  ),
  'MenuTile': () =>
      MenuTile(icon: Symbols.language, label: 'Language', onTap: () {}),
};

void main() {
  for (final MapEntry(key: name, value: build) in _widgets.entries) {
    for (final (code, expected) in const [
      ('ar', _Points.left),
      ('en', _Points.right),
    ]) {
      testWidgets('$name: chevron points ${expected.name} in $code', (
        tester,
      ) async {
        await pumpWidgetInApp(tester, child: build(), locale: Locale(code));
        final points = _chevrons(tester, find.byType(Scaffold));
        expect(points, isNotEmpty, reason: 'no chevron in $name');
        expect(points, everyElement(expected));
      });
    }
  }
}
