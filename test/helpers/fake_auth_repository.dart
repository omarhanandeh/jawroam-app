// An AuthRepository whose `/auth/me` and logout answers a test sets.

import 'dart:async';

import 'package:jawroam_app/features/auth/data/auth_repository.dart';
import 'package:jawroam_app/features/auth/domain/auth_result.dart';
import 'package:jawroam_app/features/auth/domain/otp.dart';
import 'package:jawroam_app/features/auth/domain/registration.dart';

/// Answers [me] from [meAnswers] in order (a [Me] value, an error to throw,
/// or a [Completer] whose future is returned). With none left, [me] never
/// answers. [logout] throws [logoutError] when set.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({List<Object>? meAnswers}) : meAnswers = meAnswers ?? [];

  final List<Object> meAnswers;
  int meCalls = 0;
  final List<bool> meQuiet = [];
  int logoutCalls = 0;
  Object? logoutError;

  @override
  Future<Me> me({bool quiet = false}) async {
    meCalls++;
    meQuiet.add(quiet);
    if (meAnswers.isEmpty) return Completer<Me>().future;
    final next = meAnswers.removeAt(0);
    return switch (next) {
      final Me me => me,
      final Completer<Me> c => c.future,
      _ => throw next,
    };
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    if (logoutError != null) throw logoutError!;
  }

  @override
  Future<RegisterCheck> register(RegistrationDraft draft) =>
      throw UnimplementedError();

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) => throw UnimplementedError();

  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) => throw UnimplementedError();

  @override
  Future<AuthResult> login({required String phone, required String password}) =>
      throw UnimplementedError();

  @override
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  }) => throw UnimplementedError();
}
