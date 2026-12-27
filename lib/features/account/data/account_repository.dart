// The account: edit profile, change password, language and deletion
// (API.md §5).

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_delay.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/models/json_read.dart';
import '../../../core/models/order_status.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart' show MockAuthRepository;
import '../../auth/domain/otp.dart' show AuthErrorCode;
import '../../esims/data/orders_repository.dart';
import '../domain/open_order.dart';

/// The signed-in customer's account (all 🔒). Every method throws
/// `ApiException` when the request fails.
abstract class AccountRepository {
  /// `PATCH /profile` (11.2). Only the fields given are sent.
  /// A blank [email] removes it: it's sent as `null`, never as an empty
  /// string. [currentPassword] is required by the server when [email]
  /// changes, which includes adding and removing it.
  /// Returns the updated user.
  ///
  /// Errors: 403 `wrong_password`, 409 `email_taken`, 429
  /// `too_many_attempts`, 422 `validation_failed`.
  Future<User> updateProfile({
    String? name,
    String? email,
    String? currentPassword,
  });

  /// `PUT /profile/password` (11.4). The current token stays valid.
  ///
  /// Errors: 403 `wrong_password`, 422 `password_unchanged`, 429
  /// `too_many_attempts`, 422 `validation_failed`.
  Future<void> changePassword({
    required String currentPassword,
    required String password,
  });

  /// `PATCH /settings` (11.3): saves [locale] (`ar` or `en`). Returns the
  /// updated user.
  Future<User> updateSettings({required String locale});

  /// `POST /account/delete` (11). The server deletes every token.
  ///
  /// Errors: 403 `wrong_password`, 409 `account_has_open_orders` (with
  /// `data.open_orders`, see `OpenOrdersApiException.openOrders`), 429
  /// `too_many_attempts`.
  Future<void> deleteAccount({required String currentPassword});
}

/// Answers from the fixtures in `assets/mock_api/`, with the trigger inputs
/// from its README ("Account"):
///
/// - `current_password` `wrong-pass` → 403 `wrong_password`; `locked-pass`
///   → 429 `too_many_attempts`.
/// - Email `taken@example.com` → 409 `email_taken`.
/// - A new password equal to the current one → 422 `password_unchanged`.
/// - Deletion is refused with 409 `account_has_open_orders` while the
///   mock's orders ([OrdersRepository]) include one `awaiting_payment` or
///   `processing`, or with `current_password` `open-orders`. The fixture
///   orders include both, so sign in as `790000006` (no fixture orders) to
///   delete.
class MockAccountRepository implements AccountRepository {
  MockAccountRepository(
    this._fixtures,
    this._orders, {
    User? Function()? signedInUser,
  }) : _signedInUser = signedInUser ?? (() => null);

  final MockFixtures _fixtures;
  final OrdersRepository _orders;
  final User? Function() _signedInUser;

  static const String wrongPassword = MockAuthRepository.wrongPassword;
  static const String lockedPassword = MockAuthRepository.lockedPassword;
  static const String takenEmail = MockAuthRepository.takenEmail;

  /// Refuses deletion with the error fixture's `open_orders`.
  static const String openOrdersPassword = 'open-orders';

  static const int minPassword = 8;

  @override
  Future<User> updateProfile({
    String? name,
    String? email,
    String? currentPassword,
  }) async {
    final user = await _signedIn();
    final trimmedName = name?.trim();
    final trimmedEmail = email?.trim();
    if (trimmedName != null &&
        (trimmedName.length < 2 || trimmedName.length > 100)) {
      await _fixtures.failField('name', 'الاسم لازم يكون بين 2 و100 حرف.');
    }
    if (trimmedEmail != null &&
        trimmedEmail.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmedEmail)) {
      await _fixtures.failField('email', 'الإيميل مش صحيح.');
    }
    final emailChanges =
        trimmedEmail != null &&
        trimmedEmail.toLowerCase() != (user.email ?? '').toLowerCase();
    if (emailChanges) {
      if (currentPassword == null || currentPassword.isEmpty) {
        await _fixtures.failField(
          'current_password',
          'اكتب كلمة السر الحالية عشان تغيّر الإيميل.',
        );
      }
      await _checkPassword(currentPassword);
      if (trimmedEmail.toLowerCase() == takenEmail) {
        await _fixtures.fail(AuthErrorCode.emailTaken);
      }
    }

    await _fixtures.data('profile.json', _user);
    final nextName = trimmedName ?? user.name;
    return user.copyWith(
      name: nextName,
      initials: User.initialsOf(nextName),
      email: trimmedEmail,
      clearEmail: trimmedEmail != null && trimmedEmail.isEmpty,
    );
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String password,
  }) async {
    await _signedIn();
    await _checkPassword(currentPassword);
    if (password.length < minPassword) {
      await _fixtures.failField(
        'password',
        'كلمة السر لازم تكون 8 أحرف أو أكثر.',
      );
    }
    if (password == currentPassword) {
      await _fixtures.fail(AccountErrorCode.passwordUnchanged);
    }
    await _fixtures.data('empty_ok.json', (_) => null);
  }

  @override
  Future<User> updateSettings({required String locale}) async {
    final user = await _signedIn();
    if (locale != 'ar' && locale != 'en') {
      await _fixtures.failField('locale', 'اللغة مش مدعومة.');
    }
    await _fixtures.data('profile.json', _user);
    return user.copyWith(locale: locale);
  }

  @override
  Future<void> deleteAccount({required String currentPassword}) async {
    await _signedIn();
    // The server checks the password before the orders.
    await _checkPassword(currentPassword);
    if (currentPassword == openOrdersPassword) {
      await _fixtures.fail(AccountErrorCode.accountHasOpenOrders);
    }
    final open = await _openOrders();
    if (open.isNotEmpty) {
      await MockDelay.wait();
      final base = await _fixtures.apiException(
        AccountErrorCode.accountHasOpenOrders,
      );
      throw ApiException(
        errorCode: base.errorCode,
        statusCode: base.statusCode,
        message: base.message,
        data: {
          'open_orders': [for (final order in open) order.toJson()],
        },
      );
    }
    await _fixtures.data('empty_ok.json', (_) => null);
  }

  /// The mock's orders that are `awaiting_payment` or `processing`, as
  /// `MobileOrderStatus::scopeTo()` finds them on the server.
  Future<List<OpenOrder>> _openOrders() async {
    final open = <OpenOrder>[];
    for (final status in const [
      OrderStatus.awaitingPayment,
      OrderStatus.processing,
    ]) {
      var page = 1;
      while (true) {
        final result = await _orders.list(page: page, status: status);
        for (final order in result.items) {
          open.add(
            OpenOrder(
              id: order.id,
              orderNumber: order.orderNumber,
              status: order.status,
            ),
          );
        }
        if (!result.pagination.hasMore) break;
        page++;
      }
    }
    return open;
  }

  Future<void> _checkPassword(String currentPassword) async {
    if (currentPassword == wrongPassword) {
      await _fixtures.fail(AccountErrorCode.wrongPassword);
    }
    if (currentPassword == lockedPassword) {
      await _fixtures.fail(AuthErrorCode.tooManyAttempts);
    }
  }

  /// The signed-in user. Throws like the server's `auth.mobile` middleware.
  Future<User> _signedIn() async {
    final user = _signedInUser();
    if (user == null) return _fixtures.fail(ApiErrorCode.unauthenticated);
    if (MockAuthRepository.localDigits(user.phone) ==
        MockAuthRepository.suspendedPhone) {
      await _fixtures.fail(ApiErrorCode.accountSuspended);
    }
    return user;
  }
}

/// Parses `{user: User}`, the `data` of `PATCH /profile` and
/// `PATCH /settings`.
User _user(Map<String, dynamic> data) {
  final user = readMap(data['user']);
  if (user == null) throw FormatException('Missing user: $data');
  return User.fromJson(user);
}

/// Calls the API.
class DioAccountRepository implements AccountRepository {
  DioAccountRepository(this._dio);

  final Dio _dio;

  @override
  Future<User> updateProfile({
    String? name,
    String? email,
    String? currentPassword,
  }) => _send('PATCH', '/profile', {
    'name': ?name,
    if (email != null) 'email': email.trim().isEmpty ? null : email,
    'current_password': ?currentPassword,
  }, _user);

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String password,
  }) => _send<Object?>('PUT', '/profile/password', {
    'current_password': currentPassword,
    'password': password,
    'password_confirmation': password,
  }, (_) => null);

  @override
  Future<User> updateSettings({required String locale}) =>
      _send('PATCH', '/settings', {'locale': locale}, _user);

  @override
  Future<void> deleteAccount({required String currentPassword}) =>
      _send<Object?>('POST', '/account/delete', {
        'current_password': currentPassword,
      }, (_) => null);

  Future<T> _send<T>(
    String method,
    String path,
    Map<String, dynamic> body,
    T Function(Map<String, dynamic> data) parse,
  ) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        options: Options(method: method),
      );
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

/// The [AccountRepository] for the current [ApiMode].
final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockAccountRepository(
      ref.watch(mockFixturesProvider),
      ref.watch(ordersRepositoryProvider),
      signedInUser: () => ref.read(sessionProvider).user,
    ),
    ApiMode.real => DioAccountRepository(ref.watch(dioProvider)),
  };
});
