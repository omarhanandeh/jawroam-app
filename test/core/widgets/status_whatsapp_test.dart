import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/models/order_status.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/theme/app_theme.dart';
import 'package:jawroam_app/core/widgets/pulse.dart';
import 'package:jawroam_app/core/widgets/status_badge.dart';
import 'package:jawroam_app/core/widgets/whatsapp_fab.dart';
import 'package:jawroam_app/core/widgets/whatsapp_support_card.dart';
import 'package:jawroam_app/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../helpers/widget_test_app.dart';

const _waUrl = 'https://wa.me/962790000000';

class _FakeConfig extends RemoteAppConfigNotifier {
  _FakeConfig(this.url);

  final String? url;

  @override
  RemoteAppConfig build() =>
      RemoteAppConfig(support: SupportInfo(whatsappUrl: url));
}

/// Records launched URIs; returns [result].
class _Launcher {
  _Launcher({this.result = true});

  final bool result;
  final uris = <Uri>[];

  Future<bool> call(Uri uri, LaunchMode mode) async {
    uris.add(uri);
    return result;
  }
}

Future<void> _pumpWithConfig(
  WidgetTester tester, {
  required String? url,
  required Widget child,
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [remoteAppConfigProvider.overrideWith(() => _FakeConfig(url))],
      child: MaterialApp(
        locale: locale,
        theme: AppTheme.light(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: child)),
      ),
    ),
  );
  await tester.pump();
}

BoxDecoration _badgeDecoration(WidgetTester tester) =>
    tester
            .widget<Container>(
              find
                  .descendant(
                    of: find.byType(StatusBadge),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

void main() {
  group('OrderStatus', () {
    test('parses every API value, unknown is null', () {
      expect(
        [
          'awaiting_payment',
          'processing',
          'ready',
          'active',
          'expired',
          'cancelled',
          'failed',
        ].map(OrderStatus.tryParse),
        OrderStatus.values,
      );
      expect(OrderStatus.tryParse('refunded'), isNull);
      expect(OrderStatus.tryParse(null), isNull);
    });
  });

  group('StatusBadge', () {
    const ar = {
      OrderStatus.awaitingPayment: 'بانتظار الدفع',
      OrderStatus.processing: 'قيد التجهيز',
      OrderStatus.ready: 'جاهزة للتثبيت',
      OrderStatus.active: 'نشطة',
      OrderStatus.expired: 'منتهية',
      OrderStatus.cancelled: 'ملغاة',
      OrderStatus.failed: 'فشلت',
    };
    const en = {
      OrderStatus.awaitingPayment: 'Awaiting payment',
      OrderStatus.processing: 'Processing',
      OrderStatus.ready: 'Ready to install',
      OrderStatus.active: 'Active',
      OrderStatus.expired: 'Expired',
      OrderStatus.cancelled: 'Cancelled',
      OrderStatus.failed: 'Failed',
    };

    testWidgets('every status has its own label in ar and en', (tester) async {
      for (final status in OrderStatus.values) {
        await pumpWidgetInApp(tester, child: StatusBadge(status: status));
        expect(find.text(ar[status]!), findsOneWidget, reason: '$status');
        await pumpWidgetInApp(
          tester,
          locale: const Locale('en'),
          child: StatusBadge(status: status),
        );
        expect(find.text(en[status]!), findsOneWidget, reason: '$status');
      }
    });

    test('every status has its own colours', () {
      final pairs = {
        for (final s in OrderStatus.values)
          StatusBadge.colorsFor(AppColors.light, s),
      };
      expect(pairs, hasLength(OrderStatus.values.length));
      expect({
        for (final s in OrderStatus.values)
          StatusBadge.colorsFor(AppColors.light, s).background,
      }, hasLength(OrderStatus.values.length));
    });

    testWidgets('pill with the Stitch colours (11.1, 11.1.1)', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const StatusBadge(status: OrderStatus.awaitingPayment),
      );
      var d = _badgeDecoration(tester);
      expect(d.color, AppPalette.warningSurface);
      expect(d.borderRadius, const BorderRadius.all(Radius.circular(9999)));
      final text = tester.widget<Text>(find.text('بانتظار الدفع'));
      expect(text.style!.color, AppPalette.warningText);
      expect(text.style!.fontSize, 12);

      await pumpWidgetInApp(
        tester,
        child: const StatusBadge(status: OrderStatus.active),
      );
      d = _badgeDecoration(tester);
      expect(d.color, AppPalette.successSurface);
      expect(
        tester.widget<Text>(find.text('نشطة')).style!.color,
        AppPalette.successText,
      );
    });

    testWidgets('only active has the pulsing dot', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: const StatusBadge(status: OrderStatus.active),
      );
      final dot = find.byKey(const ValueKey('statusDot'));
      expect(tester.getSize(dot), const Size(8, 8));
      expect(
        find.ancestor(of: dot, matching: find.byType(Pulse)),
        findsOneWidget,
      );
      final fade = find.descendant(
        of: find.byType(Pulse),
        matching: find.byType(FadeTransition),
      );
      final before = tester.widget<FadeTransition>(fade).opacity.value;
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.widget<FadeTransition>(fade).opacity.value, isNot(before));

      for (final status in OrderStatus.values.where(
        (s) => s != OrderStatus.active,
      )) {
        await pumpWidgetInApp(tester, child: StatusBadge(status: status));
        expect(find.byKey(const ValueKey('statusDot')), findsNothing);
      }
    });

    testWidgets('label override (06 "بانتظار التأكيد") and semantics', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: const StatusBadge(
          status: OrderStatus.awaitingPayment,
          label: 'بانتظار التأكيد',
        ),
      );
      expect(find.text('بانتظار التأكيد'), findsOneWidget);
      expect(find.bySemanticsLabel('بانتظار التأكيد'), findsOneWidget);
    });
  });

  group('WhatsAppFab', () {
    testWidgets('48px green circle; opens WhatsApp with the message', (
      tester,
    ) async {
      final launcher = _Launcher();
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: WhatsAppFab(message: 'طلب #JW-1', launcher: launcher.call),
      );
      expect(tester.getSize(find.byType(WhatsAppFab)), const Size(48, 48));
      expect(
        tester
            .widget<Material>(
              find.descendant(
                of: find.byType(WhatsAppFab),
                matching: find.byType(Material),
              ),
            )
            .color,
        AppPalette.whatsapp,
      );
      expect(find.byType(WhatsAppLogo), findsOneWidget);
      expect(find.bySemanticsLabel('تواصل معنا على واتساب'), findsOneWidget);

      await tester.tap(find.byType(WhatsAppFab));
      await tester.pump();
      expect(launcher.uris, hasLength(1));
      expect(launcher.uris.single.host, 'wa.me');
      expect(launcher.uris.single.path, '/962790000000');
      expect(launcher.uris.single.queryParameters['text'], 'طلب #JW-1');
    });

    testWidgets('hidden when the URL is missing or invalid', (tester) async {
      for (final url in [null, '', 'not a url']) {
        await _pumpWithConfig(tester, url: url, child: const WhatsAppFab());
        expect(find.byType(WhatsAppLogo), findsNothing, reason: '$url');
        expect(tester.getSize(find.byType(WhatsAppFab)), Size.zero);
      }
    });

    testWidgets('shows a toast when WhatsApp cannot be opened', (tester) async {
      final launcher = _Launcher(result: false);
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: WhatsAppFab(launcher: launcher.call),
      );
      await tester.tap(find.byType(WhatsAppFab));
      await tester.pump();
      await tester.pump();
      expect(find.text('ما قدرنا نفتح واتساب'), findsOneWidget);
    });
  });

  group('WhatsAppSupportCard', () {
    testWidgets('11.6 card: green tint, logo circle, default texts, opens', (
      tester,
    ) async {
      final launcher = _Launcher();
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: WhatsAppSupportCard(launcher: launcher.call),
      );
      expect(find.text('تواصل معنا على واتساب'), findsOneWidget);
      expect(find.text('فريقنا جاهز يساعدك 24/7'), findsOneWidget);
      final card =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(WhatsAppSupportCard),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(card.color, AppPalette.successSurface);
      expect(
        tester.getSize(find.byKey(const ValueKey('whatsappLogoCircle'))),
        const Size(48, 48),
      );

      await tester.tap(find.text('ابدأ المحادثة'));
      await tester.pump();
      expect(launcher.uris.single.toString(), _waUrl);
    });

    testWidgets('11.1.1 compact row: 40px button, 48px target, message', (
      tester,
    ) async {
      final launcher = _Launcher();
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: SizedBox(
          width: 360,
          child: WhatsAppSupportCard.compact(
            title: 'عندك مشكلة بهالطلب؟',
            subtitle: 'رح نبعت رقم الطلب مع رسالتك',
            message: 'JW-20261211-0042',
            launcher: launcher.call,
          ),
        ),
      );
      expect(find.text('عندك مشكلة بهالطلب؟'), findsOneWidget);
      final button = find.byKey(const ValueKey('whatsappCompactButton'));
      expect(tester.getSize(button).height, 40);
      final target = find.ancestor(
        of: button,
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(target.last).height, greaterThanOrEqualTo(48));
      // RTL: button on the left (end side).
      final row = tester.getRect(find.byType(WhatsAppSupportCard));
      expect(tester.getCenter(button).dx, lessThan(row.center.dx));

      await tester.tap(find.text('تواصل معنا'));
      await tester.pump();
      expect(launcher.uris.single.queryParameters['text'], 'JW-20261211-0042');
    });

    testWidgets('10.2 help row: grey pill, 32px white button, opens', (
      tester,
    ) async {
      final launcher = _Launcher();
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: SizedBox(
          width: 360,
          child: WhatsAppSupportCard.help(launcher: launcher.call),
        ),
      );
      expect(find.text('محتاج مساعدة؟'), findsOneWidget);
      expect(find.text('فريقنا متاح 24/7 على واتساب'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('whatsappHelpCircle'))),
        const Size(32, 32),
      );
      final button = find.byKey(const ValueKey('whatsappHelpButton'));
      expect(tester.getSize(button).height, 32);
      final target = find.ancestor(
        of: button,
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(target.first).height, greaterThanOrEqualTo(48));
      await tester.tap(find.text('تواصل معنا'));
      await tester.pump();
      expect(launcher.uris.single.toString(), _waUrl);
    });

    testWidgets('10.3 help card (raised): white, the whole card opens', (
      tester,
    ) async {
      final launcher = _Launcher();
      await _pumpWithConfig(
        tester,
        url: _waUrl,
        child: SizedBox(
          width: 360,
          child: WhatsAppSupportCard.help(
            raised: true,
            launcher: launcher.call,
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('whatsappHelpCircle'))),
        const Size(36, 36),
      );
      expect(find.byKey(const ValueKey('whatsappHelpButton')), findsNothing);
      await tester.tap(find.text('محتاج مساعدة؟'));
      await tester.pump();
      expect(launcher.uris.single.toString(), _waUrl);
    });

    testWidgets('hidden when the URL is missing', (tester) async {
      await _pumpWithConfig(
        tester,
        url: null,
        child: const WhatsAppSupportCard(),
      );
      expect(find.text('ابدأ المحادثة'), findsNothing);
      await _pumpWithConfig(
        tester,
        url: null,
        child: const WhatsAppSupportCard.compact(title: 'x'),
      );
      expect(find.text('x'), findsNothing);
      await _pumpWithConfig(
        tester,
        url: null,
        child: const WhatsAppSupportCard.help(),
      );
      expect(find.text('محتاج مساعدة؟'), findsNothing);
    });
  });
}
