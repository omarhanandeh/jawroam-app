// A push notification as the app sees it (API.md §6.6; TASKS T-6.3).
//
// Parsing is generic on purpose (decided 2026-12-21): any push with an
// `order_id` opens that order, whatever its `event` or `type`, so the server
// can add events later (for example an expiry reminder) without an app
// update. `event` and `type` only pick the Android channel and are logged.

import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The two Android channels of API.md §6.6.
enum PushChannel {
  /// Every order event and `topup_ready`.
  orders('orders'),

  /// `data_low`.
  usage('usage');

  const PushChannel(this.id);

  /// The `channel_id` the server sends.
  final String id;

  static PushChannel? tryParse(Object? value) {
    for (final channel in values) {
      if (channel.id == value) return channel;
    }
    return null;
  }
}

@immutable
class PushMessage {
  const PushMessage({
    this.orderId,
    this.event,
    this.type,
    this.title,
    this.body,
    this.channel = PushChannel.orders,
    this.tag,
    this.data = const {},
  });

  /// Reads a push from its FCM `data` (every value a string, §6.6) and,
  /// when the platform gives them, the notification's title, body, Android
  /// channel and tag.
  ///
  /// The channel is the one the server named; else `usage` for `data_low`
  /// and `orders` for everything else, known or not.
  factory PushMessage.fromData(
    Map<String, dynamic> data, {
    String? title,
    String? body,
    String? channelId,
    String? tag,
  }) {
    final event = _string(data['event']);
    final orderId = parseOrderId(data['order_id']);
    return PushMessage(
      orderId: orderId,
      event: event,
      type: _string(data['type']),
      title: title,
      body: body,
      channel:
          PushChannel.tryParse(channelId) ??
          (event == 'data_low' ? PushChannel.usage : PushChannel.orders),
      tag: tag ?? (orderId == null ? null : 'order-$orderId'),
      data: Map.unmodifiable(data),
    );
  }

  /// Reads [payload] from [toPayload] (a local notification's payload).
  /// `null` when it isn't one.
  static PushMessage? fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final json = jsonDecode(payload);
      if (json is! Map<String, dynamic>) return null;
      final data = json['data'];
      return PushMessage.fromData(
        data is Map<String, dynamic> ? data : const {},
        title: _string(json['title']),
        body: _string(json['body']),
        channelId: _string(json['channel']),
        tag: _string(json['tag']),
      );
    } on FormatException {
      return null;
    }
  }

  /// `order_id` as a positive integer: a string of digits (FCM sends every
  /// data value as a string) or an int. Anything else is `null`.
  static int? parseOrderId(Object? value) {
    final int? id = switch (value) {
      final int v => v,
      final String v => int.tryParse(v.trim()),
      _ => null,
    };
    return id != null && id > 0 ? id : null;
  }

  /// The order to open on a tap: `GET /esims/{orderId}`. `null` means the
  /// tap just opens the app.
  final int? orderId;

  /// For example `esim_ready`; may be one this app version doesn't know.
  final String? event;

  /// For example `order`.
  final String? type;
  final String? title;
  final String? body;
  final PushChannel channel;

  /// The tray tag (`order-{id}`): a newer push for the order replaces the
  /// older one.
  final String? tag;

  /// The raw `data`.
  final Map<String, dynamic> data;

  /// A local notification's payload holding this message.
  String toPayload() => jsonEncode({
    'data': data,
    'title': ?title,
    'body': ?body,
    'channel': channel.id,
    'tag': ?tag,
  });

  @override
  bool operator ==(Object other) =>
      other is PushMessage &&
      other.orderId == orderId &&
      other.event == event &&
      other.type == type &&
      other.title == title &&
      other.body == body &&
      other.channel == channel &&
      other.tag == tag &&
      mapEquals(other.data, data);

  @override
  int get hashCode =>
      Object.hash(orderId, event, type, title, body, channel, tag);

  @override
  String toString() => 'PushMessage($event, order $orderId, ${channel.id})';
}

String? _string(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
