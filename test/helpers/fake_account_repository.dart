// An AccountRepository whose answers a test sets.

import 'dart:async';

import 'package:jawroam_app/core/models/user.dart';
import 'package:jawroam_app/features/account/data/account_repository.dart';

/// Records every call. [deleteAnswers] are used in order for
/// [deleteAccount]: `null` succeeds, a [Completer] is waited on, anything
/// else is thrown. With none left, it succeeds. [settingsAnswers] works
/// the same for [updateSettings] (a [User] is returned).
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({
    List<Object?>? deleteAnswers,
    List<Object?>? settingsAnswers,
  }) : deleteAnswers = deleteAnswers ?? [],
       settingsAnswers = settingsAnswers ?? [];

  final List<Object?> deleteAnswers;
  final List<Object?> settingsAnswers;
  final List<String> deletePasswords = [];
  final List<String> settingsLocales = [];

  @override
  Future<void> deleteAccount({required String currentPassword}) async {
    deletePasswords.add(currentPassword);
    if (deleteAnswers.isEmpty) return;
    final next = deleteAnswers.removeAt(0);
    if (next == null) return;
    if (next is Completer<void>) return next.future;
    throw next;
  }

  @override
  Future<User> updateSettings({required String locale}) async {
    settingsLocales.add(locale);
    final next = settingsAnswers.isEmpty ? null : settingsAnswers.removeAt(0);
    if (next is User) return next;
    if (next is Completer<User>) return next.future;
    if (next != null) throw next;
    throw StateError('No settings answer queued');
  }

  @override
  Future<User> updateProfile({
    String? name,
    String? email,
    String? currentPassword,
  }) => throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String password,
  }) => throw UnimplementedError();
}
