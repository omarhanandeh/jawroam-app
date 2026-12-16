// The verification-code input (PLAN §3), from Stitch 10.1.2 "رمز التحقق":
// 6 boxes in a row, laid out left to right in both languages.
//
// One hidden TextField sits over the boxes and holds the code, so the
// platform's SMS / one-time-code autofill, paste and backspace all work as
// in any field; the boxes only draw its digits. Typing fills the next box
// (auto-advance) and backspace empties the last one (goes back).
//
// Boxes: 56 high (PLAN §3; the frame draws 48), up to 48 wide with 8px gaps,
// radius 12, white with a `border` line, digits 18/600. The box being typed
// in has a `cyanLight` border and a 2px `cyanLight` 30% ring (PLAN §0 #5:
// cyanLight is the OTP focus colour). The error state turns every border
// red and shows the message under the row, centred, as in the frame.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import '../utils/formatters.dart';

/// A [length]-digit code input.
///
/// [onChanged] gets the digits typed so far; [onCompleted] is called each
/// time the code becomes complete. [errorText] (or [hasError]) shows the
/// error state.
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    this.controller,
    this.focusNode,
    this.length = defaultLength,
    this.errorText,
    this.hasError = false,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onCompleted,
  });

  /// The server's code length (API.md §4.3: exactly 6 digits).
  static const int defaultLength = 6;

  static const double boxHeight = 56;
  static const double maxBoxWidth = 48;
  static const double gap = 8;

  /// Holds the digits (Western, no spaces).
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final int length;

  /// Shown under the boxes, which turn red.
  final String? errorText;

  /// The red boxes without a message.
  final bool hasError;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  TextEditingController? _ownController;
  FocusNode? _ownFocus;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  late String _lastText;

  @override
  void initState() {
    super.initState();
    _lastText = _controller.text;
    _controller.addListener(_changed);
    _focus.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(OtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldController = oldWidget.controller ?? _ownController;
    if (oldController != _controller) {
      oldController?.removeListener(_changed);
      _controller.addListener(_changed);
      _lastText = _controller.text;
    }
    final oldFocus = oldWidget.focusNode ?? _ownFocus;
    if (oldFocus != _focus) {
      oldFocus?.removeListener(_rebuild);
      _focus.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _focus.removeListener(_rebuild);
    _ownController?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  void _changed() {
    final text = _controller.text;
    if (text == _lastText) return;
    final wasComplete = _lastText.length == widget.length;
    _lastText = text;
    setState(() {});
    widget.onChanged?.call(text);
    if (text.length == widget.length && !wasComplete) {
      widget.onCompleted?.call(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final error = widget.errorText;
    final hasError = widget.hasError || (error != null && error.isNotEmpty);
    final text = _controller.text;
    final focused = _focus.hasFocus && widget.enabled;
    // The box the next digit goes in; the last one once the code is full.
    final active = text.length.clamp(0, widget.length - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gaps = OtpInput.gap * (widget.length - 1);
              final width = ((constraints.maxWidth - gaps) / widget.length)
                  .clamp(0.0, OtpInput.maxBoxWidth);
              return SizedBox(
                height: OtpInput.boxHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < widget.length; i++) ...[
                              if (i > 0) const SizedBox(width: OtpInput.gap),
                              _Box(
                                key: ValueKey('otpBox$i'),
                                width: width,
                                digit: i < text.length ? text[i] : null,
                                active: focused && i == active,
                                error: hasError,
                                enabled: widget.enabled,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(child: _hiddenField(t)),
                  ],
                ),
              );
            },
          ),
        ),
        if (hasError && error != null && error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Symbols.error, size: 16, color: colors.error),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      error,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelMd.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// The real field: invisible text and cursor over the boxes, so a tap on
  /// any box focuses it and a long press offers "Paste".
  Widget _hiddenField(AppLocalizations t) {
    const invisible = Colors.transparent;
    return Semantics(
      label: t.otpFieldLabel,
      child: TextField(
        key: const ValueKey('otpField'),
        controller: _controller,
        focusNode: _focus,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        autocorrect: false,
        enableSuggestions: false,
        showCursor: false,
        cursorColor: invisible,
        textDirection: TextDirection.ltr,
        style: const TextStyle(color: invisible, fontSize: 1, height: 1),
        decoration: const InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          filled: false,
          isCollapsed: true,
          counterText: '',
        ),
        inputFormatters: [OtpInputFormatter(widget.length)],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    super.key,
    required this.width,
    required this.digit,
    required this.active,
    required this.error,
    required this.enabled,
  });

  final double width;
  final String? digit;
  final bool active;
  final bool error;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final borderColor = error
        ? colors.error
        : active
        ? colors.cyanLight
        : colors.border;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: width,
      height: OtpInput.boxHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: enabled ? colors.surface : colors.surfaceLow,
        borderRadius: AppRadius.rLg,
        border: Border.all(color: borderColor, width: active ? 1.5 : 1),
        boxShadow: active
            ? [
                BoxShadow(
                  color: (error ? colors.error : colors.cyanLight).withValues(
                    alpha: 0.3,
                  ),
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Text(
        digit ?? '',
        style: AppTextStyles.headlineMd.copyWith(
          color: enabled ? colors.textPrimary : colors.textMuted,
        ),
      ),
    );
  }
}

/// Keeps only Western digits (Arabic-Indic ones are converted), at most
/// [length], with the cursor at the end.
///
/// Pasted or autofilled text that holds a whole code replaces what was
/// there. In text such as "Your code is 482913" the first run of exactly
/// [length] digits wins, otherwise the first [length] digits.
class OtpInputFormatter extends TextInputFormatter {
  OtpInputFormatter(this.length);

  final int length;

  static final RegExp _nonDigit = RegExp(r'[^0-9]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final western = toWesternDigits(newValue.text);
    final old = oldValue.text;
    // More than one character added after the old digits: a paste or an
    // autofill.
    final inserted = western.length - old.length > 1 && western.startsWith(old)
        ? western.substring(old.length)
        : null;
    final String digits;
    if (inserted != null &&
        inserted.replaceAll(_nonDigit, '').length >= length) {
      digits = _codeIn(inserted);
    } else {
      final all = western.replaceAll(_nonDigit, '');
      digits = all.length > length ? _codeIn(western) : all;
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }

  /// The code in [text], which holds at least [length] digits.
  String _codeIn(String text) {
    final run = RegExp('(?<![0-9])[0-9]{$length}(?![0-9])')
        .firstMatch(text)
        ?.group(0);
    return run ?? text.replaceAll(_nonDigit, '').substring(0, length);
  }
}
