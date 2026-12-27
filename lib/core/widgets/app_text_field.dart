// The app's text field (PLAN §3), from Stitch 10, 10.1, 11.2 and 11.4
// (bordered) and 04, 10.2 (filled).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// The look of an [AppTextField].
enum AppTextFieldVariant {
  /// White with a 1px border (10, 10.1, 11.4). The default.
  bordered,

  /// `surfaceLow` fill with a 1px border (04, 10.2).
  filled,
}

/// A labelled text field: the label above, a 48px box with radius 12, and an
/// error or helper line below.
///
/// - The error comes from [errorText], or else from a 422 `validation_failed`
///   [apiError] for the field named [apiField] (API.md §1.2). It turns the
///   border red and shows under the box.
/// - [obscure] makes it a password field with a show/hide toggle.
/// - [ltr] keeps the text, hint and cursor left-to-right in Arabic too: use
///   it for emails, passwords, codes and numbers.
/// - [labelTrailing] sits at the end of the label row (11.4 "نسيت كلمة
///   السر؟", 11.2 "موثّق").
/// - [optional] adds a muted "اختياري" at the end of the label row, and to
///   what screen readers announce.
/// - [prefix] is a widget at the start of the box, sized to its content (the
///   phone field's +962 block). It wins over [leadingIcon].
/// - [ltrBox] lays the whole box out left-to-right in Arabic too, so the
///   [prefix] sits on the left (the phone field). The label and error keep
///   the app's direction.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.semanticsLabel,
    this.labelTrailing,
    this.optional = false,
    this.hint,
    this.helperText,
    this.helperLeading,
    this.errorText,
    this.apiError,
    this.apiField,
    this.variant = AppTextFieldVariant.bordered,
    this.leadingIcon,
    this.prefix,
    this.ltrBox = false,
    this.obscure = false,
    this.ltr = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.letterSpacing,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// The label above the box, already translated.
  final String? label;

  /// What screen readers announce for the field, when it isn't [label]
  /// alone (the phone field adds "Jordan +962"). The visible label is read
  /// as part of the field, not on its own.
  final String? semanticsLabel;
  final Widget? labelTrailing;

  /// The field may be left empty.
  final bool optional;
  final String? hint;

  /// A muted line under the box, hidden while there's an error.
  final String? helperText;

  /// Before [helperText], for example the WhatsApp logo under the phone
  /// on 10.1.
  final Widget? helperLeading;

  /// A message to show as the field's error. Wins over [apiError].
  final String? errorText;

  /// A 422 response whose `errors` map may hold a message for [apiField].
  final ApiException? apiError;

  /// The API field name, such as `phone` or `email`.
  final String? apiField;

  final AppTextFieldVariant variant;
  final IconData? leadingIcon;
  final Widget? prefix;
  final bool ltrBox;
  final bool obscure;
  final bool ltr;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  /// Extra spacing between the typed characters (the phone digits).
  final double? letterSpacing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// The error shown for the given values: [errorText], or else
  /// `apiError.fieldError(apiField)`.
  static String? resolveError({
    String? errorText,
    ApiException? apiError,
    String? apiField,
  }) {
    if (errorText != null && errorText.isNotEmpty) return errorText;
    if (apiError == null || apiField == null) return null;
    return apiError.fieldError(apiField);
  }

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  @override
  void didUpdateWidget(AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.obscure != oldWidget.obscure) _hidden = widget.obscure;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final error = AppTextField.resolveError(
      errorText: widget.errorText,
      apiError: widget.apiError,
      apiField: widget.apiField,
    );
    final hasError = error != null;

    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: AppRadius.rLg,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final idle = border(hasError ? colors.error : colors.border);
    // PLAN §0 #5: focus rings use `accent`.
    final focused = border(hasError ? colors.error : colors.accent, 2);
    final textDirection = widget.ltr || widget.ltrBox
        ? TextDirection.ltr
        : null;

    Widget? suffix;
    if (widget.obscure) {
      suffix = IconButton(
        tooltip: _hidden ? t.passwordShow : t.passwordHide,
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: Icon(
          _hidden ? Symbols.visibility_off : Symbols.visibility,
          size: 20,
          color: _hidden ? colors.textMuted : colors.secondary,
        ),
      );
    }

    Widget field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: _hidden,
      enableSuggestions: !widget.obscure,
      autocorrect: !widget.obscure,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      inputFormatters: widget.inputFormatters,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textDirection: textDirection,
      textAlign: widget.ltr || widget.ltrBox ? TextAlign.left : TextAlign.start,
      style: AppTextStyles.bodyLg.copyWith(
        color: colors.textPrimary,
        letterSpacing: widget.letterSpacing,
      ),
      cursorColor: colors.accent,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintTextDirection: textDirection,
        hintStyle: AppTextStyles.bodyLg.copyWith(color: colors.outlineVariant),
        filled: true,
        fillColor: widget.variant == AppTextFieldVariant.filled
            ? colors.surfaceLow
            : colors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        prefixIcon:
            widget.prefix ??
            (widget.leadingIcon == null
                ? null
                : Icon(widget.leadingIcon, size: 20, color: colors.textMuted)),
        prefixIconConstraints: widget.prefix != null
            ? const BoxConstraints(minHeight: AppSpacing.minTouchTarget)
            : const BoxConstraints.tightFor(
                width: 44,
                height: AppSpacing.minTouchTarget,
              ),
        suffixIcon: suffix,
        suffixIconConstraints: const BoxConstraints.tightFor(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
        ),
        border: idle,
        enabledBorder: idle,
        disabledBorder: border(colors.border),
        focusedBorder: focused,
        errorBorder: idle,
        focusedErrorBorder: focused,
      ),
    );

    if (widget.ltrBox) {
      field = Directionality(textDirection: TextDirection.ltr, child: field);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label != null ||
            widget.labelTrailing != null ||
            widget.optional) ...[
          Row(
            children: [
              if (widget.label != null)
                Expanded(
                  // Read as the field's own label instead (below).
                  child: ExcludeSemantics(
                    child: Text(
                      widget.label!,
                      style: AppTextStyles.labelLg.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              if (widget.optional)
                // Read with the field's label instead (below).
                ExcludeSemantics(
                  child: Text(
                    t.fieldOptional,
                    style: AppTextStyles.labelMd.copyWith(
                      color: colors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              if (widget.labelTrailing != null) widget.labelTrailing!,
            ],
          ),
          const SizedBox(height: 6),
        ],
        if ((widget.semanticsLabel ?? widget.label) case final label?)
          Semantics(
            label: widget.optional ? '$label, ${t.fieldOptional}' : label,
            child: field,
          )
        else
          field,
        if (hasError)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: 6,
              start: AppSpacing.xs,
            ),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Symbols.error, size: 16, color: colors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      error,
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (widget.helperText != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: 6,
              start: AppSpacing.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.helperLeading != null) ...[
                  widget.helperLeading!,
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    widget.helperText!,
                    style: AppTextStyles.labelMd.copyWith(
                      color: colors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
