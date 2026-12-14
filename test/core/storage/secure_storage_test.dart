import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/core/storage/secure_storage.dart';

const user = User(
  id: 42,
  name: 'Omar Ali',
  initials: 'OA',
  email: 'omar@example.com',
  phone: '+962791234567',
  phoneVerified: true,
  locale: 'ar',
  createdAt: null,
);

const session = StoredSession(token: '12|abc', user: user);

void main() {
  late Map<String, String> values;

  setUp(() {
    values = {};
    FlutterSecureStorage.setMockInitialValues(values);
  });

  // The mock platform copies the initial map; read what it holds.
  Future<Map<String, String>> stored() =>
      const FlutterSecureStorage().readAll();

  test('reads nothing when empty', () async {
    expect(await SecureSessionStore().read(), isNull);
  });

  test('writes the token and user together under one key', () async {
    await SecureSessionStore().write(session);
    final all = await stored();
    expect(all.keys, [SecureSessionStore.key]);
    final json = jsonDecode(all[SecureSessionStore.key]!) as Map;
    expect(json['token'], '12|abc');
    expect((json['user'] as Map)['phone'], '+962791234567');
  });

  test('survives a restart (a new store reads the same storage)', () async {
    await SecureSessionStore().write(session);
    expect(await SecureSessionStore().read(), session);
  });

  test('clear removes both', () async {
    final store = SecureSessionStore();
    await store.write(session);
    await store.clear();
    expect(await stored(), isEmpty);
    expect(await store.read(), isNull);
  });

  test('a corrupt value is dropped', () async {
    FlutterSecureStorage.setMockInitialValues({
      SecureSessionStore.key: '{"token": "1|x"}',
    });
    expect(await SecureSessionStore().read(), isNull);
    expect(await stored(), isEmpty);
  });
}
