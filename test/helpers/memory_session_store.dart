import 'dart:convert';

import 'package:jawroam_app/core/storage/secure_storage.dart';

/// Keeps the session in memory, like secure storage across a restart.
class MemorySessionStore implements SessionStore {
  String? saved;
  int writes = 0;

  @override
  Future<StoredSession?> read() async => saved == null
      ? null
      : StoredSession.fromJson(jsonDecode(saved!) as Map<String, dynamic>);

  @override
  Future<void> write(StoredSession session) async {
    writes++;
    saved = jsonEncode(session.toJson());
  }

  @override
  Future<void> clear() async => saved = null;
}
