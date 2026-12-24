import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/install_card.dart';
import 'package:jawroam_app/core/widgets/qr_view.dart';
import 'package:jawroam_app/features/checkout/domain/order.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../helpers/golden.dart';
import '../../helpers/widget_test_app.dart';

const _lpa = r'LPA:1$smdp.example.com$1203-ABCD-1234';
const _ios = 'https://esimsetup.apple.com/esim_qrcode_provisioning?carddata=x';
const _android = 'https://esimsetup.android.com/esim_qrcode_provisioning?x';

EsimInstall _install({
  bool available = true,
  String? ios = _ios,
  String? android = _android,
  String? share = 'https://jawroam.com/i/mk1203Xk3',
}) => EsimInstall.fromJson({
  'available': available,
  'lpa': available ? _lpa : null,
  'ios_install_url': ios,
  'android_install_url': android,
  'qr_image_url': null,
  'share_url': share,
});

/// [card] in a scrollable page, so the tall looks fit.
Future<void> _pump(WidgetTester tester, Widget card, {Locale? locale}) async {
  tester.view.physicalSize = const Size(390, 1400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await pumpWidgetInApp(
    tester,
    locale: locale ?? const Locale('ar'),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: card,
    ),
  );
}

void main() {
  group('InstallCard', () {
    testWidgets('quick install opens the link for the platform', (
      tester,
    ) async {
      final opened = <Uri>[];
      Future<bool> launcher(Uri uri, LaunchMode mode) async {
        opened.add(uri);
        return true;
      }

      for (final (platform, url) in [
        (TargetPlatform.iOS, _ios),
        (TargetPlatform.android, _android),
      ]) {
        await _pump(
          tester,
          InstallCard(
            key: ValueKey(platform),
            install: _install(),
            platform: platform,
            launcher: launcher,
          ),
        );
        await tester.tap(find.text('تثبيت سريع'));
        await tester.pump();
        expect(opened.last, Uri.parse(url));
      }
    });

    testWidgets('a link that fails to open shows a toast', (tester) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          platform: TargetPlatform.iOS,
          launcher: (_, _) async => false,
        ),
      );
      await tester.tap(find.text('تثبيت سريع'));
      await tester.pumpAndSettle();
      expect(
        find.text('ما قدرنا نفتح التثبيت السريع. استخدم رمز QR.'),
        findsOneWidget,
      );
    });

    testWidgets('without a link for the platform, quick install is hidden', (
      tester,
    ) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(android: null),
          platform: TargetPlatform.android,
        ),
      );
      expect(find.text('تثبيت سريع'), findsNothing);
      expect(find.text('أو امسح الرمز'), findsNothing);
      expect(find.byType(QrImageView), findsOneWidget);
    });

    testWidgets('compact: the QR opens from "عرض رمز QR"', (tester) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          look: InstallCardLook.compact,
          platform: TargetPlatform.iOS,
        ),
      );
      expect(find.text('ثبّت الشريحة هلأ'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      await tester.tap(find.text('عرض رمز QR'));
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('عرض رمز QR'), findsNothing);
      expect(find.text('حفظ الصورة'), findsOneWidget);
    });

    testWidgets('compact without quick install shows the QR at once', (
      tester,
    ) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(ios: null),
          look: InstallCardLook.compact,
          platform: TargetPlatform.iOS,
        ),
      );
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('عرض رمز QR'), findsNothing);
    });

    testWidgets('not installed: delivered line, 180px QR and steps row', (
      tester,
    ) async {
      var steps = 0;
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          whatsappPhone: '+962791234567',
          platform: TargetPlatform.iOS,
          onInstallSteps: () => steps++,
        ),
      );
      expect(find.text('التثبيت'), findsOneWidget);
      expect(
        find.textContaining(
          '+962\u00A079\u00A0123\u00A04567',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(QrView)), const Size(180, 180));
      expect(find.text('امسح الرمز من جهاز ثاني'), findsOneWidget);
      expect(find.text('الشريحة مثبّتة على جهازك'), findsNothing);
      await tester.tap(find.text('خطوات التثبيت'));
      expect(steps, 1);
    });

    testWidgets('installed: check line, 160px QR and the reinstall note', (
      tester,
    ) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          look: InstallCardLook.installed,
          platform: TargetPlatform.iOS,
        ),
      );
      expect(find.text('الشريحة مثبّتة على جهازك'), findsOneWidget);
      expect(tester.getSize(find.byType(QrView)), const Size(160, 160));
      expect(
        find.text(
          'إذا حذفت الشريحة، بتقدر ترجع تثبّتها بنفس الرمز على نفس الجهاز بس',
        ),
        findsOneWidget,
      );
      expect(find.text('خطوات التثبيت'), findsNothing);
    });

    testWidgets('being prepared: no install actions', (tester) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(available: false),
          platform: TargetPlatform.iOS,
          onInstallSteps: () {},
        ),
      );
      expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('تثبيت سريع'), findsNothing);
      expect(find.byType(QrView), findsNothing);
      expect(find.text('حفظ الصورة'), findsNothing);
      expect(find.byTooltip('شارك رابط التثبيت'), findsNothing);
      expect(find.text('خطوات التثبيت'), findsOneWidget);
    });

    testWidgets('with a timeout, "being prepared" turns into "contact us"', (
      tester,
    ) async {
      var contacted = 0;
      await _pump(
        tester,
        InstallCard(
          install: _install(available: false),
          look: InstallCardLook.installed,
          onInstallSteps: () {},
          preparingTimeout: const Duration(seconds: 10),
          onContactSupport: () => contacted++,
        ),
      );
      expect(find.text('عم نجهّز شريحتك'), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const ValueKey('installLate')), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('عم نجهّز شريحتك'), findsNothing);
      expect(find.text('بيانات التثبيت تأخّرت'), findsOneWidget);
      expect(
        find.text('مش لازم تتأخر هيك. احكينا على واتساب وبنبعتلك إياها.'),
        findsOneWidget,
      );
      expect(find.text('خطوات التثبيت'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('installLateContact')));
      expect(contacted, 1);
    });

    testWidgets('the late state stays through a refresh without install '
        'data, and ends when it arrives', (tester) async {
      Widget card(EsimInstall install) => InstallCard(
        install: install,
        platform: TargetPlatform.iOS,
        preparingTimeout: const Duration(seconds: 10),
        onContactSupport: () {},
      );
      await _pump(tester, card(_install(available: false)));
      await tester.pump(const Duration(seconds: 6));
      // A refresh doesn't start the wait again.
      await _pump(tester, card(_install(available: false)));
      await tester.pump(const Duration(seconds: 4));
      expect(find.byKey(const ValueKey('installLate')), findsOneWidget);
      await _pump(tester, card(_install(available: false)));
      expect(find.byKey(const ValueKey('installLate')), findsOneWidget);

      await _pump(tester, card(_install()));
      expect(find.byKey(const ValueKey('installLate')), findsNothing);
      expect(find.text('تثبيت سريع'), findsOneWidget);
    });

    testWidgets('without a timeout it keeps waiting; without a support link '
        'the late state has no button', (tester) async {
      await _pump(tester, InstallCard(install: _install(available: false)));
      await tester.pump(const Duration(minutes: 10));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        InstallCard(
          install: _install(available: false),
          preparingTimeout: const Duration(seconds: 10),
        ),
        locale: const Locale('en'),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('The install details are late'), findsOneWidget);
      expect(find.byKey(const ValueKey('installLateContact')), findsNothing);
    });

    testWidgets('"Save image" shares a PNG of the QR', (tester) async {
      final shared = <ShareParams>[];
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          platform: TargetPlatform.iOS,
          share: (params) async => shared.add(params),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('حفظ الصورة'));
        for (var i = 0; i < 20 && shared.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pump();
      expect(shared, hasLength(1));
      final file = shared.single.files!.single;
      expect(file.mimeType, 'image/png');
      expect(shared.single.fileNameOverrides, [QrView.fileName]);
      final bytes = await tester.runAsync(file.readAsBytes);
      expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });

    testWidgets('a failed share shows a toast', (tester) async {
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          platform: TargetPlatform.iOS,
          share: (_) async => throw Exception('no sheet'),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('حفظ الصورة'));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pumpAndSettle();
      expect(
        find.text('ما قدرنا نجهّز الصورة. جرّب مرة ثانية.'),
        findsOneWidget,
      );
    });

    testWidgets('share_url is shared from the title button', (tester) async {
      final shared = <ShareParams>[];
      await _pump(
        tester,
        InstallCard(
          install: _install(),
          platform: TargetPlatform.iOS,
          share: (params) async => shared.add(params),
        ),
        locale: const Locale('en'),
      );
      await tester.tap(find.byTooltip('Share install link'));
      await tester.pump();
      expect(
        shared.single.text,
        'Jawroam eSIM install link: https://jawroam.com/i/mk1203Xk3',
      );
    });

    testWidgets('no share button without share_url', (tester) async {
      await _pump(tester, InstallCard(install: _install(share: null)));
      expect(find.byTooltip('شارك رابط التثبيت'), findsNothing);
    });

    testWidgets('the steps chevron points forward in both directions', (
      tester,
    ) async {
      // One glyph in both languages: `Icon` mirrors it in RTL. Where it
      // points on screen is checked in chevron_direction_test.dart.
      for (final (locale, icon) in [
        (const Locale('ar'), Symbols.chevron_right),
        (const Locale('en'), Symbols.chevron_right),
      ]) {
        await _pump(
          tester,
          InstallCard(
            key: ValueKey(locale),
            install: _install(),
            onInstallSteps: () {},
          ),
          locale: locale,
        );
        expect(find.byIcon(icon), findsOneWidget, reason: '$locale');
      }
    });
  });

  test('renderPng gives a square PNG', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await QrView.renderPng(_lpa, size: 256);
    expect(bytes, isA<Uint8List>());
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
  });

  group('golden', () {
    setUpAll(loadGoldenFonts);

    for (final locale in goldenLocales) {
      testWidgets('install card looks, ${locale.languageCode}', (tester) async {
        useGoldenPhone(tester);
        tester.view.physicalSize = const Size(1200, 1300) * goldenPixelRatio;
        Widget column(Widget card) => SizedBox(width: 358, child: card);
        await tester.pumpWidget(
          goldenApp(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    column(
                      Column(
                        children: [
                          InstallCard(
                            install: _install(),
                            look: InstallCardLook.compact,
                            platform: TargetPlatform.iOS,
                          ),
                          const SizedBox(height: 16),
                          InstallCard(
                            install: _install(available: false),
                            platform: TargetPlatform.iOS,
                            onInstallSteps: () {},
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    column(
                      InstallCard(
                        install: _install(),
                        whatsappPhone: '+962791234567',
                        platform: TargetPlatform.iOS,
                        onInstallSteps: () {},
                      ),
                    ),
                    const SizedBox(width: 24),
                    column(
                      InstallCard(
                        install: _install(),
                        look: InstallCardLook.installed,
                        whatsappPhone: '+962791234567',
                        platform: TargetPlatform.iOS,
                        onInstallSteps: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
            locale: locale,
          ),
        );
        await pumpUntilPainted(tester);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            '../../goldens/widgets/install_card_${locale.languageCode}.png',
          ),
        );
      });
    }
  });
}
