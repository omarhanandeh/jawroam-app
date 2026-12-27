// Sign-up (API.md §4.1, §4.3): the form kept in memory between 10.1 and
// 10.1.2, and the `POST /auth/register` result.

import '../../../core/models/json_read.dart';

/// The sign-up form, kept **in memory only** between 10.1 and 10.1.2 (it
/// holds the password, so it's never written to storage). Its fields are
/// sent again with the code in `POST /auth/otp/verify`.
class RegistrationDraft {
  const RegistrationDraft({
    required this.name,
    this.email,
    required this.phone,
    required this.password,
    required this.acceptTerms,
  });

  final String name;

  /// `null` when the customer gave none (it's optional); never blank.
  final String? email;

  /// E.164, for example `+962791234567`.
  final String phone;
  final String password;

  /// The single Terms and Privacy checkbox.
  final bool acceptTerms;

  /// The body fields of `POST /auth/register`, and the extra fields of
  /// `POST /auth/otp/verify` with purpose `register`. The page only lets a
  /// matching confirm field through (10.1), so `password_confirmation`
  /// repeats the password. Without an [email] the key is left out.
  Map<String, dynamic> toJson() => {
    'name': name,
    'email': ?email,
    'phone': phone,
    'password': password,
    'password_confirmation': password,
    'accept_terms': acceptTerms,
  };

  /// The same draft with the server's normalised [phone].
  RegistrationDraft withPhone(String phone) => RegistrationDraft(
    name: name,
    email: email,
    phone: phone,
    password: password,
    acceptTerms: acceptTerms,
  );

  @override
  bool operator ==(Object other) =>
      other is RegistrationDraft &&
      other.name == name &&
      other.email == email &&
      other.phone == phone &&
      other.password == password &&
      other.acceptTerms == acceptTerms;

  @override
  int get hashCode => Object.hash(name, email, phone, password, acceptTerms);

  // Never print the password.
  @override
  String toString() => 'RegistrationDraft($phone)';
}

/// `data` of `POST /auth/register`: the form passed; no account exists yet.
class RegisterCheck {
  const RegisterCheck({required this.phone, required this.whatsappAvailable});

  /// Parses `{phone, whatsapp_available}`. Throws [FormatException] when
  /// `phone` is missing. Only a real `true` offers WhatsApp.
  factory RegisterCheck.fromJson(Map<String, dynamic> json) {
    final phone = readNonEmptyString(json['phone']);
    if (phone == null) throw FormatException('Invalid register: $json');
    return RegisterCheck(
      phone: phone,
      whatsappAvailable: readBool(json['whatsapp_available']),
    );
  }

  /// The normalised E.164 number, sent back unchanged.
  final String phone;

  /// When `false`, the OTP sheet offers SMS only.
  final bool whatsappAvailable;

  @override
  bool operator ==(Object other) =>
      other is RegisterCheck &&
      other.phone == phone &&
      other.whatsappAvailable == whatsappAvailable;

  @override
  int get hashCode => Object.hash(phone, whatsappAvailable);

  @override
  String toString() => 'RegisterCheck($phone, whatsapp: $whatsappAvailable)';
}
