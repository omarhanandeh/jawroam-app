// The inbox repositories (API.md §5.7–5.9): the mock's paging, filter, read
// state, languages and errors; the Dio one's requests; the model's tolerant
// parsing; and the groups and times of 11.7.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/notifications/data/notifications_repository.dart';
import 'package:jawroam_app/features/notifications/domain/inbox_groups.dart';
import 'package:jawroam_app/features/notifications/domain/inbox_notification.dart';

import '../../core/network/dio_client_test.dart' show FakeAdapter, testClient;
import '../../mock_api/fixture_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  final now = DateTime.utc(2026, 12, 22, 9);

  group('MockNotificationsRepository', () {
    late MockInboxBook book;
    String? phone;
    String language = 'ar';

    MockNotificationsRepository repo() => MockNotificationsRepository(
      MockFixtures(languageCode: () => language),
      book,
      signedInPhone: () => phone,
    );

    setUp(() {
      book = MockInboxBook(now: () => now);
      phone = '+962791234567';
      language = 'ar';
    });

    test('pages of 6, newest first, the newest 15 minutes old', () async {
      final first = await repo().list();
      expect(first.items, hasLength(6));
      expect(first.pagination.hasMore, isTrue);
      expect(first.pagination.total, 9);
      expect(first.unreadCount, 2);
      expect(first.items.first.event, 'esim_ready');
      expect(
        first.items.first.createdAt,
        now.subtract(MockNotificationsRepository.newestAge),
      );
      for (var i = 1; i < first.items.length; i++) {
        expect(
          first.items[i].createdAt.isAfter(first.items[i - 1].createdAt),
          isFalse,
        );
      }

      final second = await repo().list(page: 2);
      expect(second.items, hasLength(3));
      expect(second.pagination.hasMore, isFalse);
      expect(second.items.map((n) => n.event), contains('expiry_reminder'));
      expect(second.items.last.orderId, isNull);
    });

    test('unread only', () async {
      final page = await repo().list(unreadOnly: true);
      expect(page.items, hasLength(2));
      expect(page.items.every((n) => n.isUnread), isTrue);
      expect(page.pagination.hasMore, isFalse);
    });

    test('mark one read, then all; the count follows', () async {
      final r = repo();
      final first = (await r.list()).items.first;
      final read = await r.markRead(first.id);
      expect(read.notification.id, first.id);
      expect(read.notification.isUnread, isFalse);
      expect(read.notification.readAt, now);
      expect(read.unreadCount, 1);
      expect(await r.unreadCount(), 1);
      // Again: the first read time stays.
      expect((await r.markRead(first.id)).notification.readAt, now);

      expect(await r.markAllRead(), 0);
      expect(await r.unreadCount(), 0);
      expect((await r.list(unreadOnly: true)).items, isEmpty);
      // Kept by the book, for a new repository too.
      expect((await repo().list()).unreadCount, 0);
    });

    test('an unknown id is 404 notification_not_found', () async {
      await expectLater(
        repo().markRead('00000000-0000-0000-0000-000000000000'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.errorCode, 'code', notificationNotFound)
              .having((e) => e.statusCode, 'status', 404),
        ),
      );
    });

    test('in English, the English texts', () async {
      language = 'en';
      final first = (await repo().list()).items.first;
      expect(first.title, 'Your eSIM is ready');
    });

    test('the empty phone has no entries', () async {
      phone = '+962${MockNotificationsRepository.emptyPhone}';
      final page = await repo().list();
      expect(page.items, isEmpty);
      expect(page.unreadCount, 0);
    });

    test('guests get 401', () async {
      phone = null;
      await expectLater(
        repo().list(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'code',
            ApiErrorCode.unauthenticated,
          ),
        ),
      );
    });
  });

  group('DioNotificationsRepository', () {
    late FakeAdapter adapter;
    late DioNotificationsRepository repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = DioNotificationsRepository(
        createApiDio(
          baseUrl: 'https://api.test/api/v1/mobile',
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => '1|token',
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    test('the All tab sends no unread filter', () async {
      adapter.reply(200, readFixture('notifications.json')!);
      await repo.list(page: 2, perPage: 20);
      final uri = adapter.requests.single.uri;
      expect(uri.path, '/api/v1/mobile/notifications');
      expect(uri.queryParameters, {'page': '2', 'per_page': '20'});
    });

    test('the Unread tab sends unread=1; per_page is capped at 50', () async {
      adapter.reply(200, readFixture('notifications.json')!);
      await repo.list(perPage: 200, unreadOnly: true);
      expect(adapter.requests.single.uri.queryParameters, {
        'page': '1',
        'per_page': '50',
        'unread': '1',
      });
    });

    test('read and read-all are POSTs', () async {
      adapter.reply(200, readFixture('notifications_read.json')!);
      await repo.markRead('6f1c9a0e-8b5d-5c1e-9a43-2d7f0b1e4c55');
      expect(adapter.requests.last.method, 'POST');
      expect(
        adapter.requests.last.uri.path,
        '/api/v1/mobile/notifications/6f1c9a0e-8b5d-5c1e-9a43-2d7f0b1e4c55/read',
      );
      adapter.reply(200, readFixture('notifications_read_all.json')!);
      expect(await repo.markAllRead(), 0);
      expect(
        adapter.requests.last.uri.path,
        '/api/v1/mobile/notifications/read-all',
      );
    });
  });

  group('InboxNotification.fromJson', () {
    Map<String, dynamic> item([Map<String, dynamic> changes = const {}]) => {
      'id': 'a',
      'event': 'esim_ready',
      'title': 'T',
      'body': 'B',
      'order_id': 1203,
      'read_at': null,
      'created_at': '2026-12-21T12:00:00+00:00',
      ...changes,
    };

    test('a future event is kept as it comes', () {
      final n = InboxNotification.fromJson(
        item({'event': 'brand_new_event', 'title': 'Hello'}),
      );
      expect(n.event, 'brand_new_event');
      expect(n.title, 'Hello');
    });

    test('order_id as a string, invalid or missing', () {
      expect(InboxNotification.fromJson(item({'order_id': '77'})).orderId, 77);
      expect(InboxNotification.fromJson(item({'order_id': 'x'})).orderId, null);
      expect(InboxNotification.fromJson(item({'order_id': 0})).orderId, null);
      expect(
        InboxNotification.fromJson(item()..remove('order_id')).orderId,
        null,
      );
    });

    test('no id or created_at: the row is skipped from a page', () {
      final page = InboxPage.fromJson({
        'items': [
          item({'id': null}),
          item({'created_at': 'nope'}),
          item(),
        ],
        'pagination': {
          'page': 1,
          'per_page': 20,
          'total': 3,
          'has_more': false,
        },
        'unread_count': 1,
      });
      expect(page.items, hasLength(1));
    });
  });

  group('groups and times', () {
    // Local times, so the calendar is the test machine's.
    final localNow = DateTime(2026, 12, 22, 9);

    test('today, yesterday, earlier by calendar day', () {
      expect(
        inboxGroupOf(DateTime(2026, 12, 22, 0, 5), localNow),
        InboxGroup.today,
      );
      expect(
        inboxGroupOf(DateTime(2026, 12, 21, 23, 59), localNow),
        InboxGroup.yesterday,
      );
      expect(
        inboxGroupOf(DateTime(2026, 12, 20, 23), localNow),
        InboxGroup.earlier,
      );
      // A clock ahead of the phone's: today.
      expect(inboxGroupOf(DateTime(2026, 12, 23), localNow), InboxGroup.today);
    });

    test('groupInbox keeps the order and leaves out empty groups', () {
      InboxNotification at(String id, DateTime t) => InboxNotification(
        id: id,
        event: 'x',
        title: id,
        body: '',
        orderId: null,
        readAt: null,
        createdAt: t,
      );
      final groups = groupInbox([
        at('a', DateTime(2026, 12, 22, 8)),
        at('b', DateTime(2026, 12, 19)),
        at('c', DateTime(2026, 12, 18)),
      ], localNow);
      expect(
        [for (final g in groups) g.$1],
        [InboxGroup.today, InboxGroup.earlier],
      );
      expect([for (final n in groups.last.$2) n.id], ['b', 'c']);
    });

    test('card times in both languages', () {
      const ar = Locale('ar');
      const en = Locale('en');
      final fifteen = localNow.subtract(const Duration(minutes: 15));
      expect(formatInboxTime(fifteen, ar, localNow), 'قبل 15 دقيقة');
      expect(formatInboxTime(fifteen, en, localNow), '15 minutes ago');
      final yesterday = DateTime(2026, 12, 21, 7);
      expect(formatInboxTime(yesterday, ar, localNow), 'أمس');
      expect(formatInboxTime(yesterday, en, localNow), 'Yesterday');
      expect(
        formatInboxTime(DateTime(2026, 12, 20), ar, localNow),
        'قبل يومين',
      );
      expect(
        formatInboxTime(DateTime(2026, 12, 19), ar, localNow),
        'قبل 3 أيام',
      );
      expect(
        formatInboxTime(DateTime(2026, 12, 19), en, localNow),
        '3 days ago',
      );
      expect(
        formatInboxTime(DateTime(2026, 12, 10), ar, localNow),
        '10 ديسمبر 2026',
      );
      expect(
        formatInboxTime(DateTime(2026, 12, 10), en, localNow),
        '10 December 2026',
      );
    });
  });
}
