// Delete account (11). No separate design: built from `ConfirmDialog` and a
// password field, in the ConfirmDialog style (white, radius 12, padding 24).
//
// 1. A destructive confirm ("بدك تحذف حسابك؟").
// 2. A dialog for the current password. `wrong_password` shows on the
//    field; `too_many_attempts` shows the minutes left;
//    `account_has_open_orders` shows the server's message with a link to
//    each order in `data.open_orders`.
// 3. Success clears the session; the app goes to the Store.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/password_field.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/widgets/auth_widgets.dart' show AuthNotice;
import '../domain/open_order.dart';
import 'delete_account_controller.dart';

/// Runs the whole flow from Profile.
Future<void> startDeleteAccount(BuildContext context) async {
  final t = AppLocalizations.of(context)!;
  final confirmed = await showConfirmDialog(
    context: context,
    title: t.deleteAccountConfirmTitle,
    message: t.deleteAccountConfirmMessage,
    confirmLabel: t.deleteAccountContinue,
    icon: Symbols.delete_forever,
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;

  final result = await showDialog<_Result>(
    context: context,
    barrierColor: appScrimColor(context),
    builder: (_) => const DeleteAccountDialog(),
  );
  if (!context.mounted) return;
  switch (result) {
    case _Deleted():
      context.go(AppRoutes.store);
      AppToast.show(context, t.deleteAccountDone);
    case _OpenOrder(:final id):
      context.push(AppRoutes.esimDetails(id));
    case null:
      break;
  }
}

sealed class _Result {
  const _Result();
}

class _Deleted extends _Result {
  const _Deleted();
}

class _OpenOrder extends _Result {
  const _OpenOrder(this.id);

  final int id;
}

class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    ref.read(deleteAccountControllerProvider.notifier).submit(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final state = ref.watch(deleteAccountControllerProvider);
    ref.listen(deleteAccountControllerProvider, (_, next) {
      if (next.deleted) Navigator.of(context).pop(const _Deleted());
    });
    final error = state.error;

    return PopScope(
      canPop: !state.submitting,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.rLg,
              boxShadow: AppShadows.of(context).l3,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      t.deleteAccountPasswordTitle,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMd.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    t.deleteAccountPasswordMessage,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: colors.textBody,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PasswordField(
                    controller: _password,
                    label: t.deleteAccountPasswordLabel,
                    autofocus: true,
                    enabled: !state.submitting,
                    errorText: error is DeleteWrongPassword
                        ? t.deleteAccountWrongPassword
                        : null,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      ref
                          .read(deleteAccountControllerProvider.notifier)
                          .clearError();
                      setState(() {});
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_notice(t, error) case final notice?) ...[
                    const SizedBox(height: AppSpacing.md),
                    notice,
                  ],
                  if (error case DeleteHasOpenOrders(:final orders)
                      when orders.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    for (final order in orders)
                      _OpenOrderLink(
                        order: order,
                        onTap: () =>
                            Navigator.of(context).pop(_OpenOrder(order.id)),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton.danger(
                    label: t.deleteAccountSubmit,
                    loading: state.submitting,
                    loadingLabel: t.deleteAccountDeleting,
                    expand: true,
                    onPressed: _password.text.isEmpty ? null : _submit,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: t.actionCancel,
                    expand: true,
                    onPressed: state.submitting
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _notice(AppLocalizations t, DeleteAccountError? error) =>
      switch (error) {
        null || DeleteWrongPassword() => null,
        DeleteLocked(:final minutes) => AuthNotice.warning(
          t.deleteAccountLocked(minutes),
        ),
        DeleteHasOpenOrders(:final message) => AuthNotice.warning(
          message ?? t.deleteAccountOpenOrders,
        ),
        DeleteFailed(:final offline, :final message) => AuthNotice.error(
          offline ? t.errorOfflineMessage : (message ?? t.deleteAccountFailed),
        ),
      };
}

/// "JW-20261214-0050 ›": opens the order's details.
class _OpenOrderLink extends StatelessWidget {
  const _OpenOrderLink({required this.order, required this.onTap});

  final OpenOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.rMd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Row(
          children: [
            Icon(Symbols.receipt_long, size: 20, color: colors.secondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  order.orderNumber,
                  textDirection: TextDirection.ltr,
                  style: AppTextStyles.labelLg.copyWith(
                    color: colors.secondary,
                  ),
                ),
              ),
            ),
            // Mirrors itself in RTL.
            Icon(Symbols.chevron_right, size: 18, color: colors.secondary),
          ],
        ),
      ),
    );
  }
}
