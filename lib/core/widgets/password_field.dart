// The password field (PLAN §3), from Stitch 10, 10.1, 10.3 and 11.4: an
// AppTextField with the show/hide toggle and the "8 أحرف على الأقل" hint.
//
// The rule, the strength score and its levels are here too, so the meter,
// the rule chip and the screens' "can submit" checks agree.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';
import 'app_text_field.dart';

/// How strong a password is. The meter shows these 4 levels.
enum PasswordStrength {
  /// Nothing typed yet: empty bars and no label.
  none,
  weak,
  medium,

  /// Only a password that meets [PasswordRules.isValid] can be strong.
  strong,
}

/// The app's password rule and strength score.
abstract final class PasswordRules {
  /// The server's minimum (API.md §4.1, `min:8`).
  static const int minLength = 8;

  static final RegExp _digit = RegExp(r'[0-9٠-٩۰-۹]');
  static final RegExp _lower = RegExp(r'[a-z]');
  static final RegExp _upper = RegExp(r'[A-Z]');
  static final RegExp _symbol = RegExp(r'[^a-zA-Z0-9٠-٩۰-۹\s]');

  /// At least 8 characters, including a number (PLAN §3). The server only
  /// checks the length; the app asks for a number too.
  static bool isValid(String password) =>
      password.length >= minLength && _digit.hasMatch(password);

  /// 0–4: one point each for the length, a number, both lower- and
  /// upper-case Latin letters, and a symbol (as in Stitch 10.3). Letters of
  /// other scripts, such as Arabic, count as symbols.
  static int score(String password) {
    var score = 0;
    if (password.length >= minLength) score++;
    if (_digit.hasMatch(password)) score++;
    if (_lower.hasMatch(password) && _upper.hasMatch(password)) score++;
    if (_symbol.hasMatch(password)) score++;
    return score;
  }

  /// The level for [password]: weak up to 1 point, medium at 2, strong from
  /// 3. A password that breaks the rule is at most medium, so the meter never
  /// says "strong" for one the form refuses.
  static PasswordStrength strength(String password) {
    if (password.isEmpty) return PasswordStrength.none;
    final points = score(password);
    final level = points <= 1
        ? PasswordStrength.weak
        : points == 2
        ? PasswordStrength.medium
        : PasswordStrength.strong;
    if (level == PasswordStrength.strong && !isValid(password)) {
      return PasswordStrength.medium;
    }
    return level;
  }
}

/// A labelled password field with the show/hide toggle.
///
/// [newPassword] marks it as a new password for autofill (10.1, 10.3, 11.4),
/// so password managers offer to generate and save one; otherwise it's the
/// current password (10, 11.4's current field).
class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.labelTrailing,
    this.hint,
    this.newPassword = false,
    this.variant = AppTextFieldVariant.bordered,
    this.helperText,
    this.errorText,
    this.apiError,
    this.apiField = 'password',
    this.enabled = true,
    this.autofocus = false,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;

  /// At the end of the label row (11.4 "نسيت كلمة المرور؟").
  final Widget? labelTrailing;

  /// Defaults to "8 أحرف على الأقل".
  final String? hint;
  final bool newPassword;
  final AppTextFieldVariant variant;

  /// Muted text under the field, shown while there's no error.
  final String? helperText;
  final String? errorText;
  final ApiException? apiError;
  final String apiField;
  final bool enabled;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return AppTextField(
      controller: controller,
      focusNode: focusNode,
      label: label,
      labelTrailing: labelTrailing,
      hint: hint ?? t.passwordHint,
      variant: variant,
      helperText: helperText,
      errorText: errorText,
      apiError: apiError,
      apiField: apiField,
      obscure: true,
      enabled: enabled,
      autofocus: autofocus,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: textInputAction,
      autofillHints: [
        newPassword ? AutofillHints.newPassword : AutofillHints.password,
      ],
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
