// The promo-code row of checkout (04; Stitch `bdeb977e`).
//
// Collapsed: "عندك كود خصم؟" with a chevron. Expanded: a 40px field and
// "تطبيق". Applied: the code as a green chip with "إزالة". A code that
// wasn't used shows its reason under the field: an error in red, or for
// the three informational reasons (the package discount won, no saving, the
// minimum price) a muted note.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/bidi.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/checkout_options.dart';
import '../checkout_errors.dart';

class PromoCodeRow extends StatefulWidget {
  const PromoCodeRow({
    super.key,
    required this.appliedCode,
    required this.onApply,
    required this.onRemove,
    this.reducedByFloor = false,
    this.reason,
    this.error,
    this.busy = false,
    this.enabled = true,
  });

  /// The applied code, or `null` while none is.
  final String? appliedCode;

  /// The minimum price cut the applied code's saving.
  final bool reducedByFloor;

  /// Why the last code wasn't used.
  final CouponReason? reason;

  /// "Apply" or "Remove" failed.
  final ApiException? error;

  /// "Apply" or "Remove" is in flight.
  final bool busy;

  /// `false` while another request (such as "Pay now") is in flight.
  final bool enabled;

  final ValueChanged<String> onApply;
  final VoidCallback onRemove;

  /// The server's `coupon_code` limit.
  static const int maxLength = 50;

  @override
  State<PromoCodeRow> createState() => _PromoCodeRowState();
}

class _PromoCodeRowState extends State<PromoCodeRow> {
  final _controller = TextEditingController();
  late bool _expanded = widget.reason != null || widget.error != null;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(PromoCodeRow old) {
    super.didUpdateWidget(old);
    // Removed: start again with an empty field.
    if (old.appliedCode != null && widget.appliedCode == null) {
      _controller.clear();
      _expanded = true;
    }
    if (widget.reason != null || widget.error != null) _expanded = true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canEdit => widget.enabled && !widget.busy;

  void _apply() {
    final code = _controller.text.trim();
    if (code.isEmpty || !_canEdit) return;
    FocusScope.of(context).unfocus();
    widget.onApply(code);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final applied = widget.appliedCode;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: colors.border),
      ),
      child: applied != null ? _applied(context, applied) : _entry(context),
    );
  }

  Widget _applied(BuildContext context, String code) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Symbols.confirmation_number,
                size: 20,
                color: colors.secondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Semantics(
                label: t.promoAppliedSemantics(ltrIsolate(code)),
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.successSurface,
                    borderRadius: AppRadius.rFull,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Symbols.check_circle,
                        size: 16,
                        fill: 1,
                        color: colors.success,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        code,
                        textDirection: TextDirection.ltr,
                        style: AppTextStyles.labelMd.copyWith(
                          color: colors.successText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  t.promoApplied,
                  style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
                ),
              ),
              if (widget.busy)
                const _Spinner()
              else
                TextButton(
                  onPressed: _canEdit ? widget.onRemove : null,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.secondary,
                    minimumSize: const Size(
                      AppSpacing.minTouchTarget,
                      AppSpacing.minTouchTarget,
                    ),
                  ),
                  child: Text(
                    t.promoRemove,
                    style: AppTextStyles.labelLg.copyWith(
                      color: _canEdit ? colors.secondary : colors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
          if (widget.reducedByFloor)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _Message(text: t.promoReducedByFloor, isError: false),
            ),
          if (widget.error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _Message(
                text: couponRequestErrorMessage(t, error),
                isError: true,
              ),
            ),
        ],
      ),
    );
  }

  Widget _entry(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final reason = widget.reason;
    final error = widget.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          child: InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: SizedBox(
              height: AppSpacing.minTouchTarget,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(
                      Symbols.confirmation_number,
                      size: 20,
                      color: colors.secondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        t.promoTitle,
                        style: AppTextStyles.labelLg.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Symbols.expand_more,
                        size: 20,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_expanded)
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                Row(
                  children: [
                    Expanded(child: _field(context)),
                    const SizedBox(width: AppSpacing.sm),
                    _ApplyButton(
                      label: t.promoApply,
                      busy: widget.busy,
                      onPressed: _canEdit && _controller.text.trim().isNotEmpty
                          ? _apply
                          : null,
                    ),
                  ],
                ),
                if (error != null)
                  _Message(
                    text: couponRequestErrorMessage(t, error),
                    isError: true,
                  )
                else if (reason != null)
                  _Message(
                    text: couponReasonMessage(t, reason),
                    isError: !reason.isInformational,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _field(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: AppRadius.rMd,
      borderSide: BorderSide(color: color),
    );
    final isError =
        widget.error == null &&
        widget.reason != null &&
        !widget.reason!.isInformational;
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _controller,
        enabled: _canEdit,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.start,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _apply(),
        inputFormatters: [
          LengthLimitingTextInputFormatter(PromoCodeRow.maxLength),
          const _UpperCase(),
        ],
        style: AppTextStyles.bodyMd.copyWith(color: colors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: colors.surface,
          hintText: t.promoHint,
          hintTextDirection: Directionality.of(context),
          hintStyle: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: border(colors.border),
          enabledBorder: border(isError ? colors.error : colors.border),
          disabledBorder: border(colors.border),
          focusedBorder: border(isError ? colors.error : colors.secondary),
        ),
      ),
    );
  }
}

/// "تطبيق": 40px, radius 8, `primary`.
class _ApplyButton extends StatelessWidget {
  const _ApplyButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: enabled || busy ? colors.primary : colors.surfaceHigh,
        borderRadius: AppRadius.rMd,
        child: InkWell(
          onTap: onPressed,
          borderRadius: AppRadius.rMd,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Center(
                widthFactor: 1,
                child: busy
                    ? const _Spinner(color: Colors.white)
                    : Text(
                        label,
                        style: AppTextStyles.labelMd.copyWith(
                          color: enabled ? Colors.white : colors.textMuted,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = isError ? colors.error : colors.textMuted;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              isError ? Symbols.error : Symbols.info,
              size: 16,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodyMd.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 16,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: color ?? AppColors.of(context).secondary,
    ),
  );
}

class _UpperCase extends TextInputFormatter {
  const _UpperCase();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
