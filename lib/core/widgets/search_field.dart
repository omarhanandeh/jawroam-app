// The search box (PLAN §3), from Stitch 01 and 11.6: white with a 1px
// border, radius 12, a muted search icon on the start side and a clear
// button on the end side once there's text.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// A search field that reports the query through [onChanged] once typing
/// pauses for [debounce]. Clearing and submitting report at once.
///
/// [SearchField.button] looks the same but can't be typed in: tapping it
/// runs `onTap`, for example to open the full search (01 → 01.1).
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required ValueChanged<String> this.onChanged,
    this.controller,
    this.focusNode,
    this.hint,
    this.onSubmitted,
    this.debounce = defaultDebounce,
    this.height = AppSpacing.minTouchTarget,
    this.autofocus = false,
    this.maxLength,
  }) : onTap = null;

  /// A field that only opens the search: no keyboard, no text, announced as
  /// a button labelled with [hint].
  const SearchField.button({
    super.key,
    required VoidCallback this.onTap,
    this.hint,
    this.height = AppSpacing.minTouchTarget,
  }) : onChanged = null,
       controller = null,
       focusNode = null,
       onSubmitted = null,
       debounce = defaultDebounce,
       autofocus = false,
       maxLength = null;

  /// The pause after the last keystroke before [onChanged] runs.
  static const Duration defaultDebounce = Duration(milliseconds: 300);

  /// The query, trimmed, after the debounce. `null` for [SearchField.button].
  final ValueChanged<String>? onChanged;

  /// Set only by [SearchField.button].
  final VoidCallback? onTap;

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// The placeholder, already translated ("وين بدك شريحة eSIM؟").
  final String? hint;
  final ValueChanged<String>? onSubmitted;
  final Duration debounce;

  /// 48 by default; 56 for the Store header (01).
  final double height;
  final bool autofocus;

  /// The most characters the field takes; typing and pasting stop there.
  /// No limit when `null`.
  final int? maxLength;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  TextEditingController? _ownController;
  Timer? _timer;
  String _lastReported = '';

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _lastReported = _controller.text.trim();
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_onTextChanged);
      _controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeListener(_onTextChanged);
    _ownController?.dispose();
    super.dispose();
  }

  // Rebuilds for the clear button. Text emptied from outside (the owner
  // cleared its controller) is reported like the clear button's, at once:
  // otherwise typing the same query again would look unchanged and never
  // be reported.
  void _onTextChanged() {
    if (_controller.text.trim().isEmpty && _lastReported.isNotEmpty) {
      _report('');
    }
    setState(() {});
  }

  void _scheduleReport(String value) {
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => _report(value));
  }

  void _report(String value) {
    _timer?.cancel();
    final query = value.trim();
    if (query == _lastReported) return;
    _lastReported = query;
    widget.onChanged?.call(query);
  }

  void _clear() {
    _controller.clear();
    _report('');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;

    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: AppRadius.rLg,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final iconBox = BoxConstraints.tightFor(width: 44, height: widget.height);

    final onTap = widget.onTap;
    final field = SizedBox(
      height: widget.height,
      child: TextField(
        controller: _controller,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        readOnly: onTap != null,
        canRequestFocus: onTap == null,
        enableInteractiveSelection: onTap == null,
        textInputAction: TextInputAction.search,
        inputFormatters: [
          if (widget.maxLength != null)
            LengthLimitingTextInputFormatter(widget.maxLength),
        ],
        onChanged: _scheduleReport,
        onSubmitted: (value) {
          _report(value);
          widget.onSubmitted?.call(value.trim());
        },
        style: AppTextStyles.bodyMd.copyWith(color: colors.textPrimary),
        cursorColor: colors.accent,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
          filled: true,
          fillColor: colors.surface,
          isDense: true,
          contentPadding: const EdgeInsetsDirectional.only(end: AppSpacing.md),
          prefixIcon: Icon(Symbols.search, size: 22, color: colors.textMuted),
          prefixIconConstraints: iconBox,
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: t.searchClear,
                  onPressed: _clear,
                  icon: Icon(Symbols.close, size: 20, color: colors.textMuted),
                ),
          suffixIconConstraints: BoxConstraints.tightFor(
            width: AppSpacing.minTouchTarget,
            height: widget.height,
          ),
          border: border(colors.border),
          enabledBorder: border(colors.border),
          // PLAN §0 #5: focus rings use `accent`.
          focusedBorder: border(colors.accent, 2),
        ),
      ),
    );
    if (onTap == null) return field;
    return Semantics(
      button: true,
      label: widget.hint,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: IgnorePointer(child: field),
      ),
    );
  }
}
