// Order details for an order that's ready to install (11.1.1b, Stitch
// `f3ca2f3f`; TASKS T-4.5):
// - the package card;
// - the install card: "التثبيت", the "delivered on WhatsApp" line with the
//   user's phone, quick install, the 180px QR with "حفظ الصورة", and the
//   "خطوات التثبيت" row (opens the install steps, T-4.4);
// - the shared payment card, with the discount lines;
// - the WhatsApp row, with the order number in the message.
//
// No "تحميل الفاتورة" (download invoice): it's Post-MVP. Stitch 11.1.1b has
// no status card either.
//
// While `install.available` is `false` the install card shows "being
// prepared", and the section reads the order every 15 seconds while the
// page is visible ([InstallPollingController], shared with 06a), until the
// install data arrives. If the status moves on meanwhile (activated,
// cancelled), the page reads the order again and shows that status's
// layout.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/launchers.dart' show UriLauncher;
import '../../../../core/widgets/install_card.dart';
import '../../../../core/widgets/whatsapp_support_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/domain/order.dart';
import '../esim_details_controller.dart';
import '../install_polling.dart';
import 'order_details_cards.dart';
import 'order_payment_card.dart';

class ReadySection extends ConsumerStatefulWidget {
  const ReadySection({
    super.key,
    required this.order,
    this.platform,
    this.launcher,
    this.share = defaultShareLauncher,
  });

  /// The order as the page read it (`status = ready`).
  final Order order;

  /// For the install card's quick-install link; the theme's by default.
  final TargetPlatform? platform;

  /// Opens quick install and WhatsApp; `url_launcher` when `null`. For
  /// tests.
  final UriLauncher? launcher;

  /// Opens the share sheet ("حفظ الصورة", the install link). For tests.
  final ShareLauncher share;

  @override
  ConsumerState<ReadySection> createState() => _ReadySectionState();
}

class _ReadySectionState extends ConsumerState<ReadySection>
    with WidgetsBindingObserver, PollingVisibility {
  bool _reloading = false;

  @override
  OrderPoller get poller =>
      ref.read(installPollingControllerProvider(widget.order.id).notifier);

  @override
  void initState() {
    super.initState();
    // Before the first visibility update, which is also after the frame:
    // the page has just read the order, so polling starts 15 s from now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) poller.seed(widget.order);
    });
  }

  @override
  void didUpdateWidget(ReadySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Pull to refresh read the order again: that's the latest now.
    if (!identical(widget.order, oldWidget.order)) {
      final order = widget.order;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) poller.replace(order);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final provider = installPollingControllerProvider(widget.order.id);
    ref.listen(provider, (_, next) {
      final polled = next.value;
      if (polled == null || polled.status == OrderStatus.ready) return;
      // The order moved on: the page reads it again and changes layout.
      if (_reloading) return;
      _reloading = true;
      stopPolling();
      ref.invalidate(esimDetailsProvider(widget.order.id));
    });
    final polled = ref.watch(provider).value;
    final order = polled != null && polled.status == OrderStatus.ready
        ? polled
        : widget.order;
    final phone = ref.watch(sessionProvider.select((s) => s.user?.phone));
    final install = order.esim?.install ?? EsimInstall.fromJson(null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gutter,
      children: [
        OrderPackageCard(order: order),
        InstallCard(
          key: const ValueKey('readyInstallCard'),
          install: install,
          look: InstallCardLook.notInstalled,
          whatsappPhone: phone,
          onInstallSteps: () => context.push(AppRoutes.installStepsLocation()),
          platform: widget.platform,
          launcher: widget.launcher,
          share: widget.share,
        ),
        OrderPaymentCard(order: order),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: WhatsAppSupportCard.compact(
            title: t.orderSupportTitle,
            subtitle: t.orderSupportSubtitle,
            message: t.orderSupportMessage(order.orderNumber),
            launcher: widget.launcher,
          ),
        ),
      ],
    );
  }
}
