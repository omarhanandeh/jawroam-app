import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/models/user.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<User> meUser() => MockFixtures().data(
    'auth_me.json',
    (d) => User.fromJson(d['user'] as Map<String, dynamic>),
  );

  test('parses auth_me.json', () async {
    final user = await meUser();
    expect(user.id, 42);
    expect(user.name, 'Omar Ali');
    expect(user.initials, 'OA');
    expect(user.email, 'omar@example.com');
    expect(user.phone, '+962791234567');
    expect(user.phoneVerified, isTrue);
    expect(user.locale, 'ar');
    expect(user.createdAt, DateTime.utc(2026, 11, 1, 10));
  });

  test('round-trips through JSON (the cache)', () async {
    final user = await meUser();
    final cached = jsonDecode(jsonEncode(user.toJson()));
    expect(User.fromJson(cached as Map<String, dynamic>), user);
  });

  test('toJson keeps every key, with null values', () {
    const user = User(
      id: 1,
      name: 'A',
      initials: 'A',
      email: null,
      phone: '+962790000001',
      phoneVerified: false,
      locale: 'en',
      createdAt: null,
    );
    final json = user.toJson();
    expect(json.containsKey('email'), isTrue);
    expect(json['email'], isNull);
    expect(json.containsKey('created_at'), isTrue);
    expect(User.fromJson(json), user);
  });

  test('is tolerant of missing optional fields', () {
    final user = User.fromJson({
      'id': '7',
      'name': 'omar  ali hasan',
      'phone': '+962791234567',
    });
    expect(user.id, 7);
    expect(user.initials, 'OA');
    expect(user.email, isNull);
    expect(user.phoneVerified, isFalse);
    expect(user.locale, 'ar');
    expect(user.createdAt, isNull);
  });

  test('hasEmail, and copyWith can remove the email', () async {
    final user = await meUser();
    expect(user.hasEmail, isTrue);
    expect(user.copyWith(name: 'B').email, user.email);
    final without = user.copyWith(clearEmail: true);
    expect(without.email, isNull);
    expect(without.hasEmail, isFalse);
    expect(user.copyWith(email: ' ').hasEmail, isFalse);
  });

  test('derives Arabic initials', () {
    expect(User.initialsOf('عمر علي'), 'عع');
    expect(User.initialsOf(''), '');
  });

  test('throws without id or phone', () {
    expect(() => User.fromJson({'phone': '+1'}), throwsFormatException);
    expect(() => User.fromJson({'id': 1}), throwsFormatException);
  });
}
