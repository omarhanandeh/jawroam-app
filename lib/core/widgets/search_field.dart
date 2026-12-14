// The search box (PLAN §3), from Stitch 01 and 11.6: white with a 1px
// border, radius 12, a muted search icon on the start side and a clear
// button on the end side once there's text.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// A search field that reports the query through [onChanged] once typing
/// pauses for [debounce]. Clearing and submitting report at once.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.onChanged,
    this.controller,
    this.focusNode,
    this.hint,
    this.onSubmitted,
    this.debounce = defaultDebounce,
    this.height = AppSpacing.minTouchTarget,
    this.autofocus = false,
  });

  /// The pause after the last keystroke before [onChanged] runs.
  static const Duration defaultDebounce = Duration(milliseconds: 300);

  /// The query, trimmed, after the debounce.
  final ValueChanged<String> onChanged;

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// The placeholder, already translated ("وين بدك شريحة eSIM؟").
  final String? hint;
  final ValueChanged<String>? onSubmitted;
  final Duration debounce;

  /// 48 by default; 56 for the Store header (01).
  final double height;
  final bool autofocus;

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

  // Rebuilds for the clear button.
  void _onTextChanged() => setState(() {});

  void _scheduleReport(String value) {
    _timer?.cancel();
    _timer = Timer(widget.debounce, () => _report(value));
  }

  void _report(String value) {
    _timer?.cancel();
    final query = value.trim();
    if (query == _lastReported) return;
    _lastReported = query;
    widget.onChanged(query);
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

    return SizedBox(
      height: widget.height,
      child: TextField(
        controller: _controller,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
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
  }
}
