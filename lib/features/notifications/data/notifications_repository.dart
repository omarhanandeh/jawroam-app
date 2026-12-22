// The notifications inbox (11.7): `GET /notifications`,
// `POST /notifications/{id}/read` and `POST /notifications/read-all`
// (API.md §5.7–5.9).

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_mode_provider.dart';
import '../../../core/mock/mock_delay.dart';
import '../../../core/mock/mock_fixtures.dart';
import '../../../core/mock/mock_localization.dart';
import '../../../core/models/json_read.dart';
import '../../../core/models/pagination.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/session/session_provider.dart';
import '../../auth/data/auth_repository.dart' show MockAuthRepository;
import '../domain/inbox_notification.dart';

/// The `error_code` of an unknown entry (§5.8).
const String notificationNotFound = 'notification_not_found';

/// The signed-in user's inbox (all 🔒). Every method throws `ApiException`
/// when the request fails.
abstract class NotificationsRepository {
  /// One page, newest first; with [unreadOnly], only unread entries (the
  /// Unread tab).
  Future<InboxPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    bool unreadOnly = false,
  });

  /// Marks [id] read. Safe to repeat.
  ///
  /// Errors: 404 `notification_not_found`.
  Future<InboxReadResult> markRead(String id);

  /// Marks every unread entry read. Returns the unread count (0).
  Future<int> markAllRead();
}

/// What the mock has marked read, kept for the whole app run so the list,
/// the count and `/auth/me` agree.
class MockInboxBook {
  MockInboxBook({DateTime Function()? now}) : now = now ?? clock.now;

  final DateTime Function() now;

  /// Entry id → when it was read in the mock.
  final Map<String, DateTime> read = {};
}

final mockInboxBookProvider = Provider<MockInboxBook>((ref) => MockInboxBook());

/// Answers from `notifications.json` and `notifications_page2.json`
/// (`_en` in English: the server renders `title` and `body` in the request
/// language), cut into pages of [pageSize] (`assets/mock_api/README.md`,
/// "Notifications").
///
/// - Times are moved so the newest entry is [newestAge] old, so Today,
///   Yesterday and Earlier all show whatever the date.
/// - Read state lives in the [MockInboxBook].
/// - The signed-in phone [emptyPhone] (`790000006`, which has no orders
///   either) has no entries: the empty states.
/// - An unknown id is 404 `notification_not_found`.
class MockNotificationsRepository implements NotificationsRepository {
  MockNotificationsRepository(
    this._fixtures,
    this._book, {
    String? Function()? signedInPhone,
  }) : _signedInPhone = signedInPhone ?? (() => null);

  final MockFixtures _fixtures;
  final MockInboxBook _book;
  final String? Function() _signedInPhone;

  /// The mock's page size, small so "load more" is reachable.
  static const int pageSize = 6;

  /// The phone with no entries.
  static const String emptyPhone = '790000006';

  /// How old the newest entry is.
  static const Duration newestAge = Duration(minutes: 15);

  @override
  Future<InboxPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    bool unreadOnly = false,
  }) async {
    final all = await _entries();
    final matching = [
      for (final e in all)
        if (!unreadOnly || e['read_at'] == null) e,
    ];
    final start = (page - 1) * pageSize;
    final items = start < 0 || start >= matching.length
        ? <Map<String, dynamic>>[]
        : matching.sublist(start, (start + pageSize).clamp(0, matching.length));
    final body = await _fixtures.load('notifications.json');
    body['data'] = {
      'items': items,
      'pagination': {
        'page': page,
        'per_page': pageSize,
        'total': matching.length,
        'has_more': start + pageSize < matching.length,
      },
      'unread_count': _unread(all),
    };
    await MockDelay.wait();
    return ApiResponse.parse(body, InboxPage.fromJson).data;
  }

  @override
  Future<InboxReadResult> markRead(String id) async {
    final all = await _entries();
    final entry = all.where((e) => e['id'] == id).firstOrNull;
    if (entry == null) return _fixtures.fail(notificationNotFound);
    if (entry['read_at'] == null) {
      final at = _book.now();
      _book.read[id] = at;
      entry['read_at'] = _wire(at);
    }
    final body = await _fixtures.load('notifications_read.json');
    body['data'] = {'notification': entry, 'unread_count': _unread(all)};
    await MockDelay.wait();
    return ApiResponse.parse(body, InboxReadResult.fromJson).data;
  }

  @override
  Future<int> markAllRead() async {
    final all = await _entries();
    final at = _book.now();
    for (final e in all) {
      if (e['read_at'] == null) {
        _book.read[e['id'] as String] = at;
      }
    }
    return _fixtures.data(
      'notifications_read_all.json',
      (d) => readInt(d['unread_count']) ?? 0,
    );
  }

  /// The unread count, as `/auth/me` gives it.
  Future<int> unreadCount() async => _unread(await _entries());

  static int _unread(List<Map<String, dynamic>> all) =>
      all.where((e) => e['read_at'] == null).length;

  /// Every entry of the signed-in user, newest first, in the current
  /// language, with the book's read state and moved times.
  Future<List<Map<String, dynamic>>> _entries() async {
    final local = await _signedIn();
    if (local == emptyPhone) return [];
    final english = MockLocalization.needed(_fixtures.languageCode?.call());
    final suffix = english ? '_en' : '';
    final all = <Map<String, dynamic>>[
      for (final name in ['notifications', 'notifications_page2'])
        for (final item
            in ((await _fixtures.load('$name$suffix.json'))['data']
                    as Map)['items']
                as List)
          Map<String, dynamic>.from(item as Map),
    ];
    if (all.isEmpty) return all;
    final newest = DateTime.parse(all.first['created_at'] as String);
    final shift = _book.now().subtract(newestAge).difference(newest);
    for (final e in all) {
      final id = e['id'] as String;
      e['created_at'] = _wire(
        DateTime.parse(e['created_at'] as String).add(shift),
      );
      final readAt = e['read_at'];
      if (readAt is String) {
        e['read_at'] = _wire(DateTime.parse(readAt).add(shift));
      }
      final read = _book.read[id];
      if (read != null) e['read_at'] = _wire(read);
    }
    return all;
  }

  static String _wire(DateTime t) =>
      '${t.toUtc().toIso8601String().split('.').first}+00:00';

  Future<String> _signedIn() async {
    final phone = _signedInPhone();
    if (phone == null) return _fixtures.fail(ApiErrorCode.unauthenticated);
    final local = MockAuthRepository.localDigits(phone);
    if (local == MockAuthRepository.suspendedPhone) {
      return _fixtures.fail(ApiErrorCode.accountSuspended);
    }
    return local;
  }
}

/// Calls the API.
class DioNotificationsRepository implements NotificationsRepository {
  DioNotificationsRepository(this._dio);

  final Dio _dio;

  @override
  Future<InboxPage> list({
    int page = 1,
    int perPage = Pagination.defaultPerPage,
    bool unreadOnly = false,
  }) => _send(
    'GET',
    '/notifications',
    InboxPage.fromJson,
    query: {
      'page': page,
      'per_page': perPage.clamp(1, Pagination.maxPerPage),
      if (unreadOnly) 'unread': 1,
    },
  );

  @override
  Future<InboxReadResult> markRead(String id) => _send(
    'POST',
    '/notifications/${Uri.encodeComponent(id)}/read',
    InboxReadResult.fromJson,
  );

  @override
  Future<int> markAllRead() => _send(
    'POST',
    '/notifications/read-all',
    (d) => readInt(d['unread_count']) ?? 0,
  );

  Future<T> _send<T>(
    String method,
    String path,
    T Function(Map<String, dynamic> data) parse, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        queryParameters: query,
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

/// The [NotificationsRepository] for the current [ApiMode].
final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return switch (ref.watch(apiModeProvider)) {
    ApiMode.mock => MockNotificationsRepository(
      ref.watch(mockFixturesProvider),
      ref.watch(mockInboxBookProvider),
      signedInPhone: () => ref.read(sessionProvider).user?.phone,
    ),
    ApiMode.real => DioNotificationsRepository(ref.watch(dioProvider)),
  };
});
