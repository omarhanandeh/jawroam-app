// The eSIM install QR code (PLAN §3 `InstallCard`; Stitch 11.1.1b and
// 11.1.1c): a white box with a 1px border, radius 8 and 12px padding, with
// the code in `textPrimary`.
//
// The code is drawn on the device from `install.lpa`. When there's no LPA,
// or it can't be encoded, the server's `qr_image_url` is shown instead.
//
// "Save image" (T-3.8) renders the same code to a PNG with [QrView.renderPng]
// and hands it to the system share sheet through [shareQrImage], where the
// user picks "Save Image" (iOS) or Photos / Files (Android). No gallery
// plugin and no Android storage permission are used. iOS asks for
// `NSPhotoLibraryAddUsageDescription`, given in `ios/Runner/*.lproj`.

import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Opens the system share sheet; `SharePlus.instance.share` by default.
/// Tests pass their own.
typedef ShareLauncher = Future<void> Function(ShareParams params);

Future<void> _share(ShareParams params) async {
  await SharePlus.instance.share(params);
}

/// The default [ShareLauncher].
const ShareLauncher defaultShareLauncher = _share;

class QrView extends StatelessWidget {
  const QrView({super.key, this.lpa, this.qrImageUrl, this.size = 180});

  /// `install.lpa`, encoded on the device.
  final String? lpa;

  /// `install.qr_image_url`, used when there's no [lpa] or it can't be
  /// encoded.
  final String? qrImageUrl;

  /// The outer size of the white box: 180 on 11.1.1b, 160 on 11.1.1c.
  final double size;

  /// The padding inside the box.
  static const double padding = 12;

  /// The name of the saved PNG.
  static const String fileName = 'jawroam-esim-qr.png';

  /// [lpa] as a PNG of [size] × [size] pixels: the code in `textPrimary` on
  /// white, with a quiet zone of 8% on each side so scanners read it.
  ///
  /// Throws when [lpa] can't be encoded.
  static Future<Uint8List> renderPng(String lpa, {int size = 1024}) async {
    final painter = _painter(lpa);
    final margin = (size * 0.08).roundToDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint()..color = Colors.white,
    );
    canvas.translate(margin, margin);
    painter.paint(canvas, Size.square(size - margin * 2));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('QR image has no PNG data');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }

  static QrPainter _painter(String lpa) => QrPainter(
    data: lpa,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    gapless: true,
    eyeStyle: const QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: AppPalette.textPrimary,
    ),
    dataModuleStyle: const QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: AppPalette.textPrimary,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Semantics(
      image: true,
      label: t.installQrSemantics,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: colors.border),
          borderRadius: AppRadius.rMd,
        ),
        child: _code(context),
      ),
    );
  }

  Widget _code(BuildContext context) {
    final lpa = this.lpa;
    if (lpa != null && lpa.isNotEmpty) {
      return QrImageView(
        data: lpa,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.white,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        gapless: true,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: AppPalette.textPrimary,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: AppPalette.textPrimary,
        ),
        errorStateBuilder: (context, _) => _image(context),
      );
    }
    return _image(context);
  }

  Widget _image(BuildContext context) {
    final url = qrImageUrl;
    final colors = AppColors.of(context);
    final placeholder = ColoredBox(color: colors.surfaceLow);
    if (url == null || url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.contain,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}

/// Renders [lpa] with [QrView.renderPng] and opens the share sheet with the
/// PNG. [origin] is where the sheet points from on iPad.
///
/// Throws when the image can't be rendered or the sheet can't be opened;
/// the caller shows a message.
Future<void> shareQrImage(
  String lpa, {
  Rect? origin,
  ShareLauncher share = defaultShareLauncher,
}) async {
  final bytes = await QrView.renderPng(lpa);
  await share(
    ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: 'image/png', name: QrView.fileName),
      ],
      fileNameOverrides: const [QrView.fileName],
      sharePositionOrigin: origin,
    ),
  );
}

/// The global rectangle of [context]'s render box, for
/// `sharePositionOrigin`, or `null` when it isn't laid out.
Rect? shareOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
