// Auth: sign-up, OTP, login, password reset, logout and `/auth/me`
// (API.md §4).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_delay.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/network/interceptors/session_expiry_interceptor.dart';
import '../../../core/session/session_provider.dart';
import '../../notifications/data/notifications_repository.dart';
import '../domain/auth_result.dart';
import '../domain/otp.dart';
import '../domain/registration.dart';

/// Signs customers up and in. Every method throws `ApiException` when the
/// request fails. Phones are E.164 (`+962791234567`).
abstract class AuthRepository {
  /// Sign-up step 1 (`POST /auth/register`): checks the form and creates
  /// **nothing**. Returns the normalised phone and whether WhatsApp can be
  /// offered for the code.
  Future<RegisterCheck> register(RegistrationDraft draft);

  /// Sends or resends a code (`POST /auth/otp/send`). The result's
  /// `channel` is the one actually used.
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  });

  /// Checks a code (`POST /auth/otp/verify`).
  ///
  /// For [OtpPurpose.register] this is sign-up step 2: [draft] is required
  /// and its fields are sent with the code; the account is created and an
  /// [OtpVerifiedRegister] is returned. For [OtpPurpose.reset] [draft] is
  /// ignored and an [OtpVerifiedReset] is returned.
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  });

  /// `POST /auth/login`.
  Future<AuthResult> login({required String phone, required String password});

  /// `POST /auth/reset-password` with the token from [verifyOtp]. Signs the
  /// user in.
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  });

  /// `POST /auth/logout`: deletes the current token on the server.
  Future<void> logout();

  /// `GET /auth/me`.
  ///
  /// With [quiet], a 401 or 403 `account_suspended` doesn't end the session
  /// on its own (the API client normally does that for every 🔒 call): the
  /// caller decides. The session check at Splash uses it.
  Future<Me> me({bool quiet = false});
}

/// The result of [AuthRepository.verifyOtp].
sealed class OtpVerification {
  const OtpVerification();
}

/// `purpose = register`: the account was created and signed in.
class OtpVerifiedRegister extends OtpVerification {
  const OtpVerifiedRegister(this.auth);

  final AuthResult auth;
}

/// `purpose = reset`: a one-time token for the new password.
class OtpVerifiedReset extends OtpVerification {
  const OtpVerifiedReset(this.resetToken);

  final ResetToken resetToken;
}

void _checkDraft(OtpPurpose purpose, RegistrationDraft? draft) {
  if (purpose == OtpPurpose.register && draft == null) {
    throw ArgumentError.notNull('draft');
  }
}

/// Answers from the fixtures in `assets/mock_api/`, with the trigger inputs
/// from its README, and remembers what the server would:
///
/// - Accounts exist only after [verifyOtp] with `register` succeeds (or a
///   login), so a second sign-up with the same phone gets `phone_taken`.
/// - Sends per phone, so the 60 s cooldown and the 1-hour block after 4
///   sends behave like `OtpService`.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(
    this._fixtures, {
    String? Function()? signedInPhone,
    DateTime Function()? now,
    Future<int> Function()? unreadNotifications,
  }) : _signedInPhone = signedInPhone ?? (() => null),
       _now = now ?? DateTime.now,
       // ignore: prefer_initializing_formals
       _unreadNotifications = unreadNotifications;

  final MockFixtures _fixtures;
  final String? Function() _signedInPhone;
  final DateTime Function() _now;

  /// The mock inbox's unread count for `/auth/me`; without it, the
  /// fixture's.
  final Future<int> Function()? _unreadNotifications;

  /// `OtpService`'s rules (API.md §4.2).
  static const Duration cooldown = Duration(seconds: 60);
  static const Duration blockFor = Duration(hours: 1);
  static const int maxSends = 4;

  // Local digits (`790000000`) of the README's trigger phones.
  static const String takenPhone = '790000000';
  static const String cooldownPhone = '790000001';
  static const String blockedPhone = '790000002';
  static const String sendFailsPhone = '790000003';
  static const String noWhatsappPhone = '790000004';
  static const String badResetPhone = '790000005';
  static const String unknownPhone = '790000007';
  static const String noEmailPhone = '790000008';
  static const String suspendedPhone = '790000009';
  static const String takenEmail = 'taken@example.com';
  static const String rateLimitEmail = 'ratelimit@example.com';
  static const String wrongPassword = 'wrong-pass';
  static const String lockedPassword = 'locked-pass';

  /// Accounts by local digits.
  final Map<String, User> _accounts = {};
  final Map<String, _Sends> _sends = {};

  /// The local digits of [phone]: `+962791234567`, `0791234567` and
  /// `791234567` all give `791234567`.
  static String localDigits(String phone) {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('962')) digits = digits.substring(3);
    if (digits.startsWith('0')) digits = digits.substring(1);
    return digits;
  }

  static String _e164(String phone) => '+962${localDigits(phone)}';

  bool _isTaken(String local) =>
      local == takenPhone || _accounts.containsKey(local);

  /// [unknownPhone] has no account until it signs up; any other phone does.
  bool _isUnknown(String local) =>
      local == unknownPhone && !_accounts.containsKey(local);

  /// The fixture's [user] as the owner of [local]; [noEmailPhone] has no
  /// email.
  static User _owner(User user, String local, {bool? phoneVerified}) =>
      user.copyWith(
        phone: _e164(local),
        phoneVerified: phoneVerified,
        clearEmail: local == noEmailPhone,
      );

  Future<Never> _validation(String field, String message) async {
    await MockDelay.wait();
    final base = await _fixtures.apiException(ApiErrorCode.validationFailed);
    throw ApiException(
      errorCode: base.errorCode,
      statusCode: base.statusCode,
      message: base.message,
      errors: {
        field: [message],
      },
    );
  }

  Future<Never> _withData(String code, Map<String, dynamic> data) async {
    await MockDelay.wait();
    final base = await _fixtures.apiException(code);
    throw ApiException(
      errorCode: base.errorCode,
      statusCode: base.statusCode,
      message: base.message,
      data: data,
    );
  }

  @override
  Future<RegisterCheck> register(RegistrationDraft draft) async {
    final local = localDigits(draft.phone);
    final email = draft.email?.trim().toLowerCase();
    if (local.length != 9 || !local.startsWith('7')) {
      return _validation('phone', 'رقم الموبايل مش صحيح.');
    }
    if (!draft.acceptTerms) {
      return _validation('accept_terms', 'لازم توافق على الشروط.');
    }
    if (email == rateLimitEmail) {
      return _fixtures.fail(ApiErrorCode.tooManyRequests);
    }
    if (_isTaken(local)) return _fixtures.fail(AuthErrorCode.phoneTaken);
    if (email == takenEmail) return _fixtures.fail(AuthErrorCode.emailTaken);

    final check = await _fixtures.data(
      'auth_register.json',
      RegisterCheck.fromJson,
    );
    return RegisterCheck(
      phone: _e164(local),
      whatsappAvailable: local != noWhatsappPhone && check.whatsappAvailable,
    );
  }

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) async {
    final local = localDigits(phone);
    final now = _now();
    switch (local) {
      case cooldownPhone:
        return _fixtures.fail(AuthErrorCode.otpCooldown);
      case blockedPhone:
        return _fixtures.fail(AuthErrorCode.otpBlocked);
      case sendFailsPhone:
        return _fixtures.fail(AuthErrorCode.otpSendFailed);
    }
    if (purpose == OtpPurpose.register && _isTaken(local)) {
      return _fixtures.fail(AuthErrorCode.phoneTaken);
    }
    if (purpose == OtpPurpose.reset && _isUnknown(local)) {
      return _fixtures.fail(AuthErrorCode.accountNotFound);
    }

    var sends = _sends[local];
    if (sends != null && sends.blockedUntil != null) {
      if (now.isBefore(sends.blockedUntil!)) {
        return _withData(AuthErrorCode.otpBlocked, {
          'resend_cooldown': null,
          'blocked_until': sends.blockedUntil!.toUtc().toIso8601String(),
        });
      }
      sends = null; // The block is over: a new cycle.
    }
    if (sends != null) {
      final wait = sends.last.add(cooldown).difference(now);
      if (wait > Duration.zero) {
        return _withData(AuthErrorCode.otpCooldown, {
          // Rounded up, so it never says 0 while still refusing.
          'resend_cooldown': (wait.inMilliseconds / 1000).ceil(),
          'blocked_until': null,
        });
      }
    }

    final count = (sends?.count ?? 0) + 1;
    _sends[local] = _Sends(
      count: count,
      last: now,
      blockedUntil: count >= maxSends ? now.add(blockFor) : null,
    );

    final sent = await _fixtures.data(
      'auth_otp_send.json',
      OtpSendResult.fromJson,
    );
    return OtpSendResult(
      phone: _e164(local),
      // WhatsApp isn't available for this number: the server uses SMS.
      channel: local == noWhatsappPhone ? OtpChannel.sms : channel,
      expiresIn: sent.expiresIn,
      resendCooldown: cooldown.inSeconds,
      sendsRemaining: maxSends - count,
    );
  }

  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) async {
    _checkDraft(purpose, draft);
    final local = localDigits(phone);

    // The server's order: fields, email, code, then the account.
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      return _validation('code', 'الرمز لازم يكون 6 أرقام.');
    }
    if (purpose == OtpPurpose.register &&
        draft!.email?.trim().toLowerCase() == takenEmail) {
      return _fixtures.fail(AuthErrorCode.emailTaken);
    }
    switch (code) {
      case '000000':
        return _fixtures.fail(AuthErrorCode.otpInvalid);
      case '111111':
        return _fixtures.fail(AuthErrorCode.otpExpired);
      case '222222':
        return _fixtures.fail(AuthErrorCode.otpMaxAttempts);
      case '333333':
        return _fixtures.fail(AuthErrorCode.otpNotFound);
    }

    if (purpose == OtpPurpose.reset) {
      _sends.remove(local);
      return OtpVerifiedReset(
        await _fixtures.data('auth_otp_verify_reset.json', ResetToken.fromJson),
      );
    }

    if (_isTaken(local)) return _fixtures.fail(AuthErrorCode.phoneTaken);
    final created = await _fixtures.data(
      'auth_otp_verify_register.json',
      AuthResult.fromJson,
    );
    final name = draft!.name.trim();
    final user = created.user.copyWith(
      name: name,
      initials: User.initialsOf(name),
      email: draft.email?.trim(),
      clearEmail: draft.email == null,
      phone: _e164(local),
      phoneVerified: true,
    );
    _accounts[local] = user;
    _sends.remove(local);
    return OtpVerifiedRegister(AuthResult(token: created.token, user: user));
  }

  @override
  Future<AuthResult> login({
    required String phone,
    required String password,
  }) async {
    final local = localDigits(phone);
    if (_isUnknown(local)) {
      return _fixtures.fail(AuthErrorCode.accountNotFound);
    }
    if (password == wrongPassword) {
      return _fixtures.fail(AuthErrorCode.invalidCredentials);
    }
    if (password == lockedPassword) {
      return _fixtures.fail(AuthErrorCode.tooManyAttempts);
    }
    if (local == suspendedPhone) {
      return _fixtures.fail(ApiErrorCode.accountSuspended);
    }
    final result = await _fixtures.data('auth_login.json', AuthResult.fromJson);
    final user = _accounts[local] ?? _owner(result.user, local);
    _accounts[local] = user;
    return AuthResult(token: result.token, user: user);
  }

  @override
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  }) async {
    final local = localDigits(phone);
    if (local == badResetPhone) {
      return _fixtures.fail(AuthErrorCode.invalidResetToken);
    }
    if (password.length < 8) {
      return _validation('password', 'كلمة السر لازم تكون 8 أحرف أو أكثر.');
    }
    final result = await _fixtures.data(
      'auth_reset_password.json',
      AuthResult.fromJson,
    );
    final user =
        _accounts[local] ?? _owner(result.user, local, phoneVerified: true);
    _accounts[local] = user;
    return AuthResult(token: result.token, user: user);
  }

  @override
  Future<void> logout() async {
    await _signedIn();
    await _fixtures.data('empty_ok.json', (_) => null);
  }

  @override
  Future<Me> me({bool quiet = false}) async {
    final local = await _signedIn();
    final me = await _fixtures.data('auth_me.json', Me.fromJson);
    return Me(
      user: _accounts[local] ?? _owner(me.user, local),
      esims: me.esims,
      unreadNotifications:
          await _unreadNotifications?.call() ?? me.unreadNotifications,
    );
  }

  /// The signed-in phone's local digits. Throws like the server's
  /// `auth.mobile` middleware for 🔒 calls.
  Future<String> _signedIn() async {
    final phone = _signedInPhone();
    if (phone == null) return _fixtures.fail(ApiErrorCode.unauthenticated);
    final local = localDigits(phone);
    if (local == suspendedPhone) {
      return _fixtures.fail(ApiErrorCode.accountSuspended);
    }
    return local;
  }
}

class _Sends {
  const _Sends({required this.count, required this.last, this.blockedUntil});

  final int count;
  final DateTime last;
  final DateTime? blockedUntil;
}

/// Calls the API.
class DioAuthRepository implements AuthRepository {
  DioAuthRepository(this._dio, {this.deviceName});

  final Dio _dio;

  /// Sent as `device_name` with the calls that create a token, and stored
  /// with it. Not sent when `null` (the server uses `"{platform} app"`).
  final String? deviceName;

  Map<String, dynamic> get _device => {
    if (deviceName != null && deviceName!.isNotEmpty) 'device_name': deviceName,
  };

  @override
  Future<RegisterCheck> register(RegistrationDraft draft) =>
      _post('/auth/register', draft.toJson(), RegisterCheck.fromJson);

  @override
  Future<OtpSendResult> sendOtp({
    required String phone,
    required OtpPurpose purpose,
    required OtpChannel channel,
  }) => _post('/auth/otp/send', {
    'phone': phone,
    'purpose': purpose.wire,
    'channel': channel.wire,
  }, OtpSendResult.fromJson);

  @override
  Future<OtpVerification> verifyOtp({
    required String phone,
    required String code,
    required OtpPurpose purpose,
    RegistrationDraft? draft,
  }) {
    _checkDraft(purpose, draft);
    final body = {
      // The draft first, so its phone never replaces the one verified.
      if (purpose == OtpPurpose.register) ...draft!.toJson(),
      'phone': phone,
      'purpose': purpose.wire,
      'code': code,
      ..._device,
    };
    return _post<OtpVerification>(
      '/auth/otp/verify',
      body,
      (data) => switch (purpose) {
        OtpPurpose.register => OtpVerifiedRegister(AuthResult.fromJson(data)),
        OtpPurpose.reset => OtpVerifiedReset(ResetToken.fromJson(data)),
      },
    );
  }

  @override
  Future<AuthResult> login({required String phone, required String password}) =>
      _post('/auth/login', {
        'phone': phone,
        'password': password,
        ..._device,
      }, AuthResult.fromJson);

  @override
  Future<AuthResult> resetPassword({
    required String phone,
    required String resetToken,
    required String password,
  }) => _post('/auth/reset-password', {
    'phone': phone,
    'reset_token': resetToken,
    'password': password,
    'password_confirmation': password,
    ..._device,
  }, AuthResult.fromJson);

  @override
  Future<void> logout() =>
      _post<Object?>('/auth/logout', const {}, (_) => null);

  @override
  Future<Me> me({bool quiet = false}) async {
    try {
      final response = await _dio.get<Object?>(
        '/auth/me',
        options: quiet
            ? Options(extra: {SessionExpiryInterceptor.skipKey: true})
            : null,
      );
      return ApiResponse.parse(
        response.data,
        Me.fromJson,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }

  Future<T> _post<T>(
    String path,
    Map<String, dynamic> body,
    T Function(Map<String, dynamic> data) parse,
  ) async {
    try {
      final response = await _dio.post<Object?>(path, data: body);
      return ApiResponse.parse(
        response.data,
        parse,
        statusCode: response.statusCode,
      ).data;
    } on DioException catch (e) {
      throw e.apiException;
    }
  }
}

/// The [AuthRepository] for the current [ApiMode].
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockAuthRepository(
      ref.watch(mockFixturesProvider),
      signedInPhone: () => ref.read(sessionProvider).user?.phone,
      unreadNotifications: () =>
          switch (ref.read(notificationsRepositoryProvider)) {
            final MockNotificationsRepository inbox => inbox.unreadCount(),
            _ => Future.value(0),
          },
    ),
    ApiMode.real => DioAuthRepository(
      ref.watch(dioProvider),
      deviceName: ref.watch(clientInfoProvider).deviceModel,
    ),
  };
});
