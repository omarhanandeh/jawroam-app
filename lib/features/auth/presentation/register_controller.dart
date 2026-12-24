// Sign up (10.1): `POST /auth/register` (API.md §4.1), the field errors the
// page shows, and the in-memory draft kept until 10.1.2 creates the account.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/keep_alive.dart';
import '../data/auth_repository.dart';
import '../domain/otp.dart';
import '../domain/registration.dart';

/// A sign-up form field, by its API name (the keys of a 422 `errors` map).
enum RegisterField {
  name('name'),
  email('email'),
  phone('phone'),
  password('password'),
  confirmation('password_confirmation'),
  acceptTerms('accept_terms');

  const RegisterField(this.wire);

  final String wire;
}

/// The error under one field: the server's own [message] (422), or [taken]
/// (409 `phone_taken` / `email_taken`), which the page words itself.
@immutable
class RegisterFieldError {
  const RegisterFieldError.message(String this.message) : taken = false;
  const RegisterFieldError.taken() : message = null, taken = true;

  final String? message;
  final bool taken;

  @override
  bool operator ==(Object other) =>
      other is RegisterFieldError &&
      other.message == message &&
      other.taken == taken;

  @override
  int get hashCode => Object.hash(message, taken);

  @override
  String toString() =>
      taken ? 'RegisterFieldError.taken' : 'RegisterFieldError($message)';
}

/// The sign-up form's state.
@immutable
class RegisterState {
  const RegisterState({
    this.submitting = false,
    this.fieldErrors = const {},
    this.failure,
  });

  final bool submitting;

  /// Errors shown under their fields.
  final Map<RegisterField, RegisterFieldError> fieldErrors;

  /// A failure that belongs to no field (offline, rate limit, server
  /// error), shown as a notice at the top of the card.
  final ApiException? failure;

  RegisterFieldError? errorFor(RegisterField field) => fieldErrors[field];

  RegisterState copyWith({
    bool? submitting,
    Map<RegisterField, RegisterFieldError>? fieldErrors,
    ApiException? failure,
    bool clearFailure = false,
  }) => RegisterState(
    submitting: submitting ?? this.submitting,
    fieldErrors: fieldErrors ?? this.fieldErrors,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  bool operator ==(Object other) =>
      other is RegisterState &&
      other.submitting == submitting &&
      mapEquals(other.fieldErrors, fieldErrors) &&
      other.failure?.errorCode == failure?.errorCode;

  @override
  int get hashCode => Object.hash(
    submitting,
    Object.hashAllUnordered(
      fieldErrors.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    failure?.errorCode,
  );

  @override
  String toString() =>
      'RegisterState(submitting: $submitting, fieldErrors: $fieldErrors, '
      'failure: ${failure?.errorCode})';
}

/// A form that passed `POST /auth/register`: the [draft] (with the server's
/// normalised phone) and the server's answer. 10.1.1 and 10.1.2 read it.
@immutable
class SignUpDraft {
  const SignUpDraft({required this.draft, required this.check});

  final RegistrationDraft draft;
  final RegisterCheck check;

  /// The normalised E.164 phone, sent back unchanged.
  String get phone => check.phone;

  /// When `false`, the OTP sheet offers SMS only.
  bool get whatsappAvailable => check.whatsappAvailable;

  @override
  bool operator ==(Object other) =>
      other is SignUpDraft && other.draft == draft && other.check == check;

  @override
  int get hashCode => Object.hash(draft, check);

  @override
  String toString() => 'SignUpDraft($check)';
}

/// Holds the [SignUpDraft] **in memory only**: it has the password, so it's
/// never written to storage. It's auto-disposed, so it's gone once no
/// sign-up screen (10.1, 10.1.2) watches it any more, that is when the user
/// leaves the flow, and with the app process.
class RegistrationDraftNotifier extends Notifier<SignUpDraft?> {
  @override
  SignUpDraft? build() => null;

  void set(SignUpDraft draft) => state = draft;

  void clear() => state = null;
}

final registrationDraftProvider =
    NotifierProvider.autoDispose<RegistrationDraftNotifier, SignUpDraft?>(
      RegistrationDraftNotifier.new,
    );

/// Sends the form to `POST /auth/register`, which checks it and creates
/// nothing, and keeps the draft on success.
class RegisterController extends Notifier<RegisterState> {
  @override
  RegisterState build() => const RegisterState();

  /// Checks [draft] with the server. On success keeps it (with the server's
  /// phone) in [registrationDraftProvider] and returns it; on failure shows
  /// the errors and returns `null`. Does nothing while a check is in flight.
  Future<SignUpDraft?> submit(RegistrationDraft draft) =>
      ref.keepAliveDuring(() => _submit(draft));

  Future<SignUpDraft?> _submit(RegistrationDraft draft) async {
    if (state.submitting) return null;
    state = const RegisterState(submitting: true);
    // Keep the draft provider alive across the call, even if the page
    // goes away meanwhile.
    final keep = ref.listen(registrationDraftProvider, (_, _) {});
    try {
      final check = await ref.read(authRepositoryProvider).register(draft);
      final kept = SignUpDraft(
        draft: draft.withPhone(check.phone),
        check: check,
      );
      if (!ref.mounted) return null;
      ref.read(registrationDraftProvider.notifier).set(kept);
      state = const RegisterState();
      return kept;
    } on ApiException catch (e) {
      if (ref.mounted) showError(e);
      return null;
    } finally {
      keep.close();
    }
  }

  /// Shows [e] on its fields, keeping what the user typed. Used after a
  /// failed [submit], and by 10.1.2 when `otp/verify` returns
  /// `phone_taken`, `email_taken` or `validation_failed` (T-2.9).
  void showError(ApiException e) => state = stateFor(e);

  /// Clears the error under [field], for example when it's edited. A
  /// notice goes too: the user is changing the form.
  void clearField(RegisterField field) {
    if (state.submitting) return;
    if (!state.fieldErrors.containsKey(field) && state.failure == null) return;
    state = RegisterState(
      fieldErrors: Map.of(state.fieldErrors)..remove(field),
    );
  }

  /// The page's state for [e].
  static RegisterState stateFor(ApiException e) {
    switch (e.errorCode) {
      case AuthErrorCode.phoneTaken:
        return const RegisterState(
          fieldErrors: {RegisterField.phone: RegisterFieldError.taken()},
        );
      case AuthErrorCode.emailTaken:
        return const RegisterState(
          fieldErrors: {RegisterField.email: RegisterFieldError.taken()},
        );
      case ApiErrorCode.validationFailed:
        final errors = {
          for (final field in RegisterField.values)
            if (e.fieldError(field.wire) case final message?)
              field: RegisterFieldError.message(message),
        };
        // A 422 for no field the form has: show it as a notice.
        if (errors.isEmpty) return RegisterState(failure: e);
        return RegisterState(fieldErrors: errors);
      default:
        return RegisterState(failure: e);
    }
  }
}

/// The sign-up form. Disposed with the page.
final registerControllerProvider =
    NotifierProvider.autoDispose<RegisterController, RegisterState>(
      RegisterController.new,
    );

/// The checks the form makes before the CTA is enabled. They match the
/// server's rules (API.md §4.1), so a valid form is only refused for a
/// taken phone or email.
abstract final class RegisterRules {
  static const int nameMin = 2;
  static const int nameMax = 100;
  static const int emailMax = 255;

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// 2–100 characters once trimmed.
  static bool isValidName(String name) {
    final length = name.trim().characters.length;
    return length >= nameMin && length <= nameMax;
  }

  /// A plausible address of at most 255 characters, once trimmed.
  static bool isValidEmail(String email) {
    final value = email.trim();
    return value.length <= emailMax && _email.hasMatch(value);
  }
}
