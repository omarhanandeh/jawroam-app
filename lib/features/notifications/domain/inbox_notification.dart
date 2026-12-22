// One entry of the notifications inbox (11.7, API.md §5.7).
//
// The app never builds text from `event`: `title` and `body` come from the
// server, rendered in the request language, so events added later show
// without an app update. `event` only picks an icon.

import 'package:flutter/foundation.dart';

import '../../../core/models/json_read.dart';
import '../../../core/models/pagination.dart';

@immutable
class InboxNotification {
  const InboxNotification({
    required this.id,
    required this.event,
    required this.title,
    required this.body,
    required this.orderId,
    required this.readAt,
    required this.createdAt,
  });

  /// Parses one item. Throws [FormatException] without an `id` or a
  /// `created_at`; a missing `title` or `body` reads as empty, a missing or
  /// invalid `order_id` as `null`.
  factory InboxNotification.fromJson(Map<String, dynamic> json) {
    final id = readNonEmptyString(json['id']);
    final createdAt = readDateTime(json['created_at']);
    if (id == null || createdAt == null) {
      throw FormatException('Invalid notification: $json');
    }
    final orderId = readInt(json['order_id']);
    return InboxNotification(
      id: id,
      event: readString(json['event']) ?? '',
      title: readString(json['title']) ?? '',
      body: readString(json['body']) ?? '',
      orderId: orderId != null && orderId > 0 ? orderId : null,
      readAt: readDateTime(json['read_at']),
      createdAt: createdAt,
    );
  }

  /// A UUID string (API.md §1.4), for `POST /notifications/{id}/read`.
  final String id;

  /// One of the §6.6 events, or one this version doesn't know.
  final String event;
  final String title;
  final String body;

  /// The order it's about, for Order details; `null` when it isn't about
  /// an order.
  final int? orderId;

  /// `null` while unread.
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  InboxNotification markedRead(DateTime at) => isUnread
      ? InboxNotification(
          id: id,
          event: event,
          title: title,
          body: body,
          orderId: orderId,
          readAt: at,
          createdAt: createdAt,
        )
      : this;

  @override
  bool operator ==(Object other) =>
      other is InboxNotification &&
      other.id == id &&
      other.event == event &&
      other.title == title &&
      other.body == body &&
      other.orderId == orderId &&
      other.readAt == readAt &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, event, title, body, orderId, readAt, createdAt);

  @override
  String toString() =>
      'InboxNotification($id, $event, order: $orderId, '
      '${isUnread ? 'unread' : 'read'})';
}

/// `data` of `GET /notifications`: one page and the user's unread count.
class InboxPage {
  const InboxPage({
    required this.items,
    required this.pagination,
    required this.unreadCount,
  });

  /// Rows that don't parse are skipped. Throws [FormatException] when
  /// `pagination` is missing or invalid.
  factory InboxPage.fromJson(Map<String, dynamic> json) {
    final pagination = readMap(json['pagination']);
    if (pagination == null) {
      throw FormatException('Missing pagination: $json');
    }
    return InboxPage(
      items: readList(json['items'], InboxNotification.fromJson),
      pagination: Pagination.fromJson(pagination),
      unreadCount: readInt(json['unread_count']) ?? 0,
    );
  }

  final List<InboxNotification> items;
  final Pagination pagination;

  /// All the user's unread entries, not only this page's.
  final int unreadCount;
}

/// `data` of `POST /notifications/{id}/read`.
class InboxReadResult {
  const InboxReadResult({
    required this.notification,
    required this.unreadCount,
  });

  /// Throws [FormatException] when `notification` is missing or invalid.
  factory InboxReadResult.fromJson(Map<String, dynamic> json) {
    final item = readMap(json['notification']);
    if (item == null) throw FormatException('Missing notification: $json');
    return InboxReadResult(
      notification: InboxNotification.fromJson(item),
      unreadCount: readInt(json['unread_count']) ?? 0,
    );
  }

  final InboxNotification notification;
  final int unreadCount;
}
