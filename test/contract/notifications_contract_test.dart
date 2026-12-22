// DioNotificationsRepository against the API.md fixtures (§5.7–5.9).

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/features/notifications/data/notifications_repository.dart';
import 'package:jawroam_app/features/notifications/domain/inbox_notification.dart';

import 'contract.dart';

void _expectPage(Object? result, SuccessCase c) {
  final page = result! as InboxPage;
  final items = c.data['items'] as List;
  expect(page.items, hasLength(items.length));
  for (var i = 0; i < items.length; i++) {
    _expectItem(page.items[i], items[i] as Map<String, dynamic>);
  }
  final pagination = c.data['pagination'] as Map<String, dynamic>;
  expect(page.pagination.page, pagination['page']);
  expect(page.pagination.hasMore, pagination['has_more']);
  expect(page.unreadCount, c.data['unread_count']);
}

void _expectItem(InboxNotification n, Map<String, dynamic> json) {
  expect(n.id, json['id']);
  expect(n.event, json['event']);
  expect(n.title, json['title']);
  expect(n.body, json['body']);
  expect(n.orderId, json['order_id']);
  expect(n.isUnread, json['read_at'] == null);
  expect(n.createdAt, DateTime.parse(json['created_at'] as String));
}

final notificationsContract = RepositoryContract<DioNotificationsRepository>(
  name: 'DioNotificationsRepository',
  build: DioNotificationsRepository.new,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/notifications',
      call: (repo, c) => repo.list(),
      successes: const [
        SuccessCase('notifications.json'),
        SuccessCase('notifications_page2.json'),
        SuccessCase('notifications_en.json'),
        SuccessCase('notifications_page2_en.json'),
        SuccessCase('notifications_empty.json'),
      ],
      errors: const {'validation_failed'},
      verify: _expectPage,
    ),
    EndpointContract(
      method: 'POST',
      path: '/notifications/{id}/read',
      call: (repo, c) => repo.markRead(
        ((c.data['notification'] as Map)['id'] as String?) ?? 'x',
      ),
      successes: const [SuccessCase('notifications_read.json')],
      errors: const {'notification_not_found'},
      verify: (result, c) {
        final r = result! as InboxReadResult;
        _expectItem(
          r.notification,
          c.data['notification'] as Map<String, dynamic>,
        );
        expect(r.notification.isUnread, isFalse);
        expect(r.unreadCount, c.data['unread_count']);
      },
    ),
    EndpointContract(
      method: 'POST',
      path: '/notifications/read-all',
      call: (repo, _) => repo.markAllRead(),
      successes: const [SuccessCase('notifications_read_all.json')],
      verify: (result, c) => expect(result, c.data['unread_count']),
    ),
  ],
);

void main() => runContract(notificationsContract);
