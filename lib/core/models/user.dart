// The signed-in customer (API.md §2.1).

/// A customer, as `/auth/login`, `/auth/otp/verify`, `/auth/me` and
/// `PATCH /profile` return it. Also cached with the token (T-0.11), so
/// [toJson] writes the same shape [User.fromJson] reads.
class User {
  const User({
    required this.id,
    required this.name,
    required this.initials,
    required this.email,
    required this.phone,
    required this.phoneVerified,
    required this.locale,
    required this.createdAt,
  });

  /// Parses the API's `User`. Tolerant of extra keys and of missing optional
  /// ones: `initials` is derived from `name` when missing, `email` and
  /// `created_at` may be `null`, `locale` defaults to `ar`.
  ///
  /// Throws [FormatException] when `id` or `phone` is missing or invalid.
  factory User.fromJson(Map<String, dynamic> json) {
    final id = switch (json['id']) {
      final int v => v,
      final String v => int.tryParse(v),
      _ => null,
    };
    final phone = json['phone'];
    if (id == null || phone is! String || phone.isEmpty) {
      throw FormatException('Invalid user: $json');
    }
    final name = _string(json['name']) ?? '';
    final initials = _string(json['initials']);
    final createdAt = _string(json['created_at']);
    return User(
      id: id,
      name: name,
      initials: initials == null || initials.isEmpty
          ? initialsOf(name)
          : initials,
      email: _string(json['email']),
      phone: phone,
      phoneVerified: json['phone_verified'] == true,
      locale: _string(json['locale']) ?? 'ar',
      createdAt: createdAt == null ? null : DateTime.tryParse(createdAt),
    );
  }

  final int id;
  final String name;

  /// Up to two upper-case letters, for the avatar.
  final String initials;

  /// `null` when the customer has none.
  final String? email;

  /// Whether the customer has an email. It's optional (API.md §4.1), so
  /// any text about the customer's email must check this first.
  bool get hasEmail => email != null && email!.trim().isNotEmpty;

  /// E.164, for example `+962791234567`.
  final String phone;
  final bool phoneVerified;

  /// `ar` or `en`.
  final String locale;
  final DateTime? createdAt;

  /// The first letter of each of the first two words of [name], upper case
  /// (the server's rule, API.md §2.1).
  static String initialsOf(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
      .join();

  /// [clearEmail] removes the email (a `null` [email] keeps it).
  User copyWith({
    String? name,
    String? initials,
    String? email,
    String? phone,
    bool? phoneVerified,
    String? locale,
    bool clearEmail = false,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      initials: initials ?? this.initials,
      email: clearEmail ? null : email ?? this.email,
      phone: phone ?? this.phone,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      locale: locale ?? this.locale,
      createdAt: createdAt,
    );
  }

  /// The API shape, with every key present (`null` when empty).
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'initials': initials,
    'email': email,
    'phone': phone,
    'phone_verified': phoneVerified,
    'locale': locale,
    'created_at': createdAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is User &&
      other.id == id &&
      other.name == name &&
      other.initials == initials &&
      other.email == email &&
      other.phone == phone &&
      other.phoneVerified == phoneVerified &&
      other.locale == locale &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    initials,
    email,
    phone,
    phoneVerified,
    locale,
    createdAt,
  );

  @override
  String toString() => 'User($id, $phone)';
}

String? _string(Object? value) => value is String ? value : null;
