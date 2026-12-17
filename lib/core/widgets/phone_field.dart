// The Jordanian phone field (PLAN §3), from Stitch 10.1 (bordered), 10.2
// (filled) and 11.2 (read-only, "موثّق").
//
// The box is laid out left-to-right in both languages, as in the frames: the
// 🇯🇴 +962 block, a 1×24 divider, then the 9 local digits grouped as
// `79 123 4567`. The frames' country chevron is left out: the app only takes
// Jordanian numbers (API.md §4), so there's nothing to pick.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/phone.dart';
import 'app_text_field.dart';

export 'app_text_field.dart' show AppTextFieldVariant;

/// A labelled Jordanian mobile number field.
///
/// It accepts `79…`, `079…`, `00962…` and a pasted `+962…` (also in
/// Arabic-Indic digits) and shows the local number. [onChanged] gets the
/// number in E.164 (`+962791234567`) once it's a complete Jordanian mobile,
/// and `null` until then. Read the value of a [controller] with
/// [PhoneField.e164Of].
///
/// With [readOnly] it shows [value] (E.164) on a muted +962 block and can't
/// be edited; [verified] adds the "موثّق" chip to the label row (11.2).
class PhoneField extends StatefulWidget {
  const PhoneField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.value,
    this.readOnly = false,
    this.verified = false,
    this.variant = AppTextFieldVariant.bordered,
    this.helperText,
    this.helperLeading,
    this.errorText,
    this.apiError,
    this.apiField = 'phone',
    this.enabled = true,
    this.autofocus = false,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  /// Holds the formatted local number (`79 123 4567`).
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;

  /// The number to show at first, in any accepted form (usually E.164 from
  /// the API). Used when there's no [controller].
  final String? value;

  final bool readOnly;

  /// Shows the "موثّق" chip. Meant for [readOnly] fields.
  final bool verified;

  final AppTextFieldVariant variant;
  final String? helperText;

  /// Before [helperText] (10.1: the WhatsApp logo).
  final Widget? helperLeading;

  /// Wins over [apiError].
  final String? errorText;

  /// A 422 whose `errors` may hold a message for [apiField].
  final ApiException? apiError;
  final String apiField;

  final bool enabled;
  final bool autofocus;
  final TextInputAction? textInputAction;

  /// The number in E.164, or `null` while it isn't a complete Jordanian
  /// mobile.
  final ValueChanged<String?>? onChanged;
  final ValueChanged<String?>? onSubmitted;

  /// The E.164 number in [controller]'s text, or `null`.
  static String? e164Of(TextEditingController controller) =>
      JordanPhone.toE164(controller.text);

  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<PhoneField> {
  TextEditingController? _own;

  TextEditingController get _controller => widget.controller ?? _own!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _own = TextEditingController(
        text: JordanPhone.format(widget.value ?? ''),
      );
    } else if (widget.controller!.text.isNotEmpty) {
      widget.controller!.text = JordanPhone.format(widget.controller!.text);
    }
  }

  @override
  void didUpdateWidget(PhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      _own = TextEditingController(
        text: JordanPhone.format(widget.value ?? ''),
      );
    } else if (_own != null && widget.value != oldWidget.value) {
      _own!.text = JordanPhone.format(widget.value ?? '');
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return AppTextField(
      controller: _controller,
      focusNode: widget.focusNode,
      label: widget.label,
      // The +962 block and "موثّق" are read with the label, before the
      // number, instead of on their own (T-R.4).
      semanticsLabel:
          [
            ?widget.label,
            if (widget.verified) t.phoneVerified,
            t.phoneCountryJordan,
          ].join(
            Localizations.localeOf(context).languageCode == 'ar' ? '، ' : ', ',
          ),
      labelTrailing: widget.verified
          ? const ExcludeSemantics(child: VerifiedChip())
          : null,
      hint: t.phoneHint,
      helperText: widget.helperText,
      helperLeading: widget.helperLeading,
      errorText: widget.errorText,
      apiError: widget.apiError,
      apiField: widget.apiField,
      variant: widget.variant,
      prefix: _PrefixBlock(muted: widget.readOnly),
      ltrBox: true,
      readOnly: widget.readOnly,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      keyboardType: TextInputType.phone,
      textInputAction: widget.textInputAction,
      autofillHints: widget.readOnly
          ? null
          : const [AutofillHints.telephoneNumber],
      inputFormatters: const [JordanPhoneInputFormatter()],
      letterSpacing: 0.8,
      onChanged: widget.onChanged == null
          ? null
          : (text) => widget.onChanged!(JordanPhone.toE164(text)),
      onSubmitted: widget.onSubmitted == null
          ? null
          : (text) => widget.onSubmitted!(JordanPhone.toE164(text)),
    );
  }
}

/// 🇯🇴 +962 and the divider, at the left of the box. [muted] gives it the
/// `surfaceLow` background of the read-only field (11.2).
class _PrefixBlock extends StatelessWidget {
  const _PrefixBlock({required this.muted});

  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // Read as part of the field's label (PhoneField), so it isn't read
    // after the number.
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget - 2,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: muted ? colors.surfaceLow : null,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(11),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🇯🇴', style: TextStyle(fontSize: 16, height: 1)),
                const SizedBox(width: 6),
                Text(
                  '+${JordanPhone.callingCode}',
                  style: AppTextStyles.labelLg.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 24, color: colors.border),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/// The green "موثّق" pill with a dot (11.2), for a verified phone.
class VerifiedChip extends StatelessWidget {
  const VerifiedChip({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.successSurface,
        borderRadius: AppRadius.rFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: colors.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            t.phoneVerified,
            // `successText`, not the frame's `success`: 10px green on the
            // pale surface is too faint (as StatusBadge, PLAN §1.3).
            style: AppTextStyles.labelSm.copyWith(color: colors.successText),
          ),
        ],
      ),
    );
  }
}
