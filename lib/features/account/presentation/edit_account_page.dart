// Edit account (11.2): `PATCH /profile` (API.md §5.1).
//
// An 80px avatar with the initials, the name and email fields, the
// read-only verified phone with a WhatsApp helper, and a sticky "حفظ
// التغييرات" that stays disabled until something changes (and is valid).
// The email is optional: it can be added, changed or removed, and each asks
// for the current password first (`ConfirmPasswordDialog`). "Add email" on
// Profile opens the page with the email field focused. A save updates the session user and its
// cached copy, shows a toast and goes back to Profile.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router.dart';
import '../../../core/models/user.dart';
import '../../../core/session/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../core/widgets/sticky_cta_bar.dart';
import '../../../core/widgets/whatsapp_fab.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/register_controller.dart' show RegisterRules;
import '../../auth/presentation/widgets/auth_widgets.dart' show AuthNotice;
import 'edit_account_controller.dart';
import 'widgets/confirm_password_dialog.dart';

class EditAccountPage extends ConsumerWidget {
  const EditAccountPage({super.key, this.focusEmail = false});

  /// Opens with the email field focused ("Add email" on Profile).
  final bool focusEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The route needs a signed-in user; this covers the moment after a
    // sign-out, before the redirect runs.
    final user = ref.watch(sessionProvider.select((s) => s.user));
    if (user == null) return const SizedBox.shrink();
    return _EditAccountForm(user: user, focusEmail: focusEmail);
  }
}

class _EditAccountForm extends ConsumerStatefulWidget {
  const _EditAccountForm({required this.user, required this.focusEmail});

  final User user;
  final bool focusEmail;

  @override
  ConsumerState<_EditAccountForm> createState() => _EditAccountFormState();
}

class _EditAccountFormState extends ConsumerState<_EditAccountForm> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _email = TextEditingController(text: widget.user.email ?? '');
  bool _dialogOpen = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  String get _newName => _name.text.trim();
  String get _newEmail => _email.text.trim();
  bool get _nameChanged => _newName != widget.user.name.trim();
  bool get _emailChanged => _newEmail != (widget.user.email ?? '').trim();
  bool get _nameValid => RegisterRules.isValidName(_newName);
  bool get _emailValid =>
      _newEmail.isEmpty || RegisterRules.isValidEmail(_newEmail);

  bool get _canSave =>
      (_nameChanged || _emailChanged) &&
      _nameValid &&
      (!_emailChanged || _emailValid);

  void _changed() {
    ref.read(editAccountControllerProvider.notifier).clearError();
    setState(() {});
  }

  Future<void> _save() async {
    if (!_canSave) return;
    FocusScope.of(context).unfocus();
    final name = _nameChanged ? _newName : null;
    if (!_emailChanged) {
      await ref.read(editAccountControllerProvider.notifier).save(name: name);
      return;
    }
    final t = AppLocalizations.of(context)!;
    _dialogOpen = true;
    final saved = await showConfirmPasswordDialog(
      context,
      name: name,
      email: _newEmail,
      message: _newEmail.isEmpty
          ? t.confirmPasswordRemoveEmailMessage
          : widget.user.hasEmail
          ? t.confirmPasswordMessage
          : t.confirmPasswordAddEmailMessage,
    );
    _dialogOpen = false;
    if (saved && mounted) _done();
  }

  void _done() {
    final t = AppLocalizations.of(context)!;
    AppToast.show(context, t.editAccountSaved, icon: Symbols.check_circle);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.account);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final state = ref.watch(editAccountControllerProvider);
    ref.listen(editAccountControllerProvider, (previous, next) {
      if (!_dialogOpen && previous?.saving == true && next.saved) _done();
    });
    final error = state.error;
    final fieldErrors = error is EditFieldErrors ? error : null;

    final nameError =
        fieldErrors?.name ??
        (_name.text.isNotEmpty && _nameChanged && !_nameValid
            ? t.editAccountNameInvalid
            : null);
    final emailError =
        fieldErrors?.email ??
        (fieldErrors?.emailTaken == true ? t.registerEmailTaken : null) ??
        (_emailChanged && !_emailValid ? t.registerEmailInvalid : null);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppTopBar(title: t.editAccountTitle, showBack: true),
      bottomNavigationBar: StickyCtaBar(
        cta: AppButton.primary(
          label: t.editAccountSave,
          leadingIcon: Symbols.check,
          loading: state.saving && !_dialogOpen,
          loadingLabel: t.editAccountSaving,
          expand: true,
          onPressed: _canSave && !state.saving ? _save : null,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.sm,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _Avatar(initials: widget.user.initials)),
                  const SizedBox(height: AppSpacing.xl),
                  if (error case EditFailed(
                    :final offline,
                    :final message,
                  )) ...[
                    AuthNotice.error(
                      offline
                          ? t.errorOfflineMessage
                          : (message ?? t.editAccountFailed),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          controller: _name,
                          label: t.registerNameLabel,
                          hint: t.registerNameHint,
                          leadingIcon: Symbols.person,
                          errorText: nameError,
                          enabled: !state.saving,
                          keyboardType: TextInputType.name,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          onChanged: (_) => _changed(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppTextField(
                          controller: _email,
                          label: t.registerEmailLabel,
                          optional: true,
                          autofocus: widget.focusEmail,
                          hint: t.registerEmailHint,
                          leadingIcon: Symbols.mail,
                          errorText: emailError,
                          enabled: !state.saving,
                          ltr: true,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.email],
                          onChanged: (_) => _changed(),
                          onSubmitted: (_) => _save(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PhoneField(
                    label: t.phoneLabel,
                    value: widget.user.phone,
                    readOnly: true,
                    verified: widget.user.phoneVerified,
                  ),
                  const SizedBox(height: 6),
                  const _PhoneHelper(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 80px navy circle with the initials in white (Stitch 11.2).
class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: Container(
        width: 80,
        height: 80,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
          boxShadow: AppShadows.of(context).l1,
        ),
        child: Text(
          initials,
          style: AppTextStyles.headlineXl.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}

/// "على هالرقم بتوصلك الشريحة عبر واتساب. ما بتقدر تغيّره. لأي مساعدة
/// تواصل معنا على واتساب", the last word a link to support. Without a
/// support URL the support sentence is left out.
class _PhoneHelper extends ConsumerStatefulWidget {
  const _PhoneHelper();

  @override
  ConsumerState<_PhoneHelper> createState() => _PhoneHelperState();
}

class _PhoneHelperState extends ConsumerState<_PhoneHelper> {
  final _tap = TapGestureRecognizer();

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = AppColors.of(context);
    final url = supportWhatsAppUrl(ref);
    final style = AppTextStyles.labelMd.copyWith(
      color: colors.textMuted,
      fontWeight: FontWeight.w400,
    );
    _tap.onTap = url == null
        ? null
        : () => openSupportChat(
            context,
            url: url,
            message: t.editAccountPhoneSupportMessage,
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: t.editAccountPhoneHelper),
            if (url != null) ...[
              TextSpan(text: ' ${t.editAccountPhoneSupportLead} '),
              TextSpan(
                text: t.editAccountPhoneSupportLink,
                recognizer: _tap,
                semanticsLabel: t.editAccountPhoneSupportLink,
                style: style.copyWith(
                  color: colors.secondary,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: colors.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
