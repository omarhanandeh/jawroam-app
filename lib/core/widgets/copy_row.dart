// A value the user copies to paste elsewhere, such as the CliQ alias, the
// amount and the payment reference (PLAN §3 `CopyRow`).
//
// Two looks, both from Stitch:
// - [CopyRow] (04b): a white box (radius 8, 1px border, 10px padding) with a
//   10/500 muted label, the 14/700 value and an optional 10/500 helper
//   (muted, or red for a warning), and a "نسخ" pill (`surfaceLow`,
//   `secondary` 12/600) at the end. The whole box copies, so the tap area is
//   bigger than the pill.
// - [CopyRow.inline] (11.1.1a payment card): a 14/400 muted label at the
//   start, and at the end the 14/600 value with a 16px `content_copy` icon,
//   which turns into a green check for a moment after copying.
//
// Copying puts [CopyRow.copyValue] (or the value) on the clipboard without
// any bidi marks or isolates, and shows the "copied" toast.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/bidi.dart';
import 'app_toast.dart';

enum _CopyRowLook { boxed, inline }

class CopyRow extends StatefulWidget {
  /// The boxed row of 04b.
  const CopyRow({
    super.key,
    required this.label,
    required this.value,
    this.copyValue,
    this.helper,
    this.helperIsWarning = false,
    this.ltr = true,
  }) : _look = _CopyRowLook.boxed;

  /// The inline row of the 11.1.1a payment card.
  const CopyRow.inline({
    super.key,
    required this.label,
    required this.value,
    this.copyValue,
    this.ltr = true,
  }) : helper = null,
       helperIsWarning = false,
       _look = _CopyRowLook.inline;

  /// For example "رقم المرجع" / "Reference".
  final String label;

  /// What's shown, such as "JAWROAM", "482913" or a formatted price.
  final String value;

  /// What's copied, when it differs from [value]: for example the bare
  /// amount "8.55" while [value] shows "8.55 د.أ". Bidi marks are removed
  /// either way.
  final String? copyValue;

  /// A note under the value, for example "حوّل المبلغ بالزبط".
  final String? helper;

  /// Shows [helper] in the error colour, as the 04b reference note.
  final bool helperIsWarning;

  /// Lays [value] out left to right (codes, numbers). Turn it off for a
  /// value that follows the text direction, such as a price from
  /// `Money.format` with an isolated number.
  final bool ltr;

  final _CopyRowLook _look;

  /// The text put on the clipboard.
  String get clipboardText => stripBidiMarks(copyValue ?? value).trim();

  /// How long the inline check stays after copying.
  static const Duration checkDuration = Duration(milliseconds: 1500);

  @override
  State<CopyRow> createState() => _CopyRowState();
}

class _CopyRowState extends State<CopyRow> {
  bool _copied = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final t = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: widget.clipboardText));
    if (!mounted) return;
    AppToast.show(context, t.copiedToast, icon: Symbols.check_circle);
    setState(() => _copied = true);
    _reset?.cancel();
    _reset = Timer(CopyRow.checkDuration, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final semantics = t.copyValueSemantics(widget.label, widget.clipboardText);
    return Semantics(
      container: true,
      button: true,
      label: semantics,
      onTap: _copy,
      excludeSemantics: true,
      child: switch (widget._look) {
        _CopyRowLook.boxed => _boxed(context),
        _CopyRowLook.inline => _inline(context),
      },
    );
  }

  Widget _value(TextStyle style) {
    final text = Text(widget.value, style: style);
    return widget.ltr
        ? Directionality(textDirection: TextDirection.ltr, child: text)
        : text;
  }

  Widget _boxed(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final radius = BorderRadius.circular(AppRadius.md);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _copy,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.label,
                      style: AppTextStyles.labelSm.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _value(
                        AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (widget.helper case final helper?) ...[
                      const SizedBox(height: 2),
                      Text(
                        helper,
                        style: AppTextStyles.labelSm.copyWith(
                          color: widget.helperIsWarning
                              ? colors.error
                              : colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _copied ? colors.successSurface : colors.surfaceLow,
                  borderRadius: radius,
                ),
                child: Text(
                  _copied ? t.copiedShort : t.copyAction,
                  style: AppTextStyles.labelMd.copyWith(
                    color: _copied ? colors.successText : colors.secondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inline(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            widget.label,
            style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        InkWell(
          onTap: _copy,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: ConstrainedBox(
            // The minimum touch target (T-R.4).
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _value(
                    AppTextStyles.labelLg.copyWith(color: colors.textPrimary),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _copied ? Symbols.check : Symbols.content_copy,
                    size: 16,
                    color: _copied ? colors.success : colors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
