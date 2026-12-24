// The full-area error state (PLAN §3), from Stitch 10.4b: a 56px muted icon
// (`wifi_off` when offline), a title, a message and a "try again" button.

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'app_button.dart';

/// Shows why a load failed, with a retry button when [onRetry] is set.
///
/// For an [ApiException] it shows the server's message (safe to show, API.md
/// §1.2). With no response (`network_error`) it shows the offline icon and
/// text; anything else, or an exception without a message, gets the generic
/// text. [title] and [message] override what [error] gives.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    this.error,
    this.onRetry,
    this.title,
    this.message,
    this.secondaryLabel,
    this.onSecondary,
  });

  final Object? error;
  final VoidCallback? onRetry;

  /// A second way out under the retry button, such as "Back to store" on
  /// a page nothing can be popped from. Shown when both are set.
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? title;
  final String? message;

  bool get _offline =>
      error is ApiException &&
      (error! as ApiException).errorCode == ApiErrorCode.networkError;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final t = AppLocalizations.of(context)!;
    final offline = _offline;
    final serverMessage = offline
        ? null
        : switch (error) {
            final ApiException e => e.message,
            _ => null,
          };

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.xl,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Symbols.wifi_off : Symbols.error,
              size: 56,
              color: colors.textMuted,
            ),
            const SizedBox(height: AppSpacing.md),
            Semantics(
              header: true,
              child: Text(
                title ?? (offline ? t.errorOfflineTitle : t.errorGenericTitle),
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineLg.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                message ??
                    serverMessage ??
                    (offline ? t.errorOfflineMessage : t.errorGenericMessage),
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd.copyWith(color: colors.textMuted),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              // AppButton loosens its constraints, so a bare minWidth is
              // lost: size the box to the label (at least 168px) and let
              // the button fill it.
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 168),
                child: IntrinsicWidth(
                  child: AppButton.primary(
                    label: t.actionRetry,
                    expand: true,
                    onPressed: onRetry,
                  ),
                ),
              ),
            ],
            if (secondaryLabel != null && onSecondary != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(label: secondaryLabel!, onPressed: onSecondary),
            ],
          ],
        ),
      ),
    );
  }
}
