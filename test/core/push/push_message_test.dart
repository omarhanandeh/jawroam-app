// T-6.3: reading pushes. Generic by design: any order_id opens that order,
// whatever the event.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/push/push_message.dart';

void main() {
  group('PushMessage.fromData', () {
    // Every event in API.md §6.6, plus ones this version doesn't know.
    for (final event in [
      'esim_ready',
      'payment_reminder',
      'order_rejected',
      'order_cancelled',
      'order_failed',
      'data_low',
      'topup_ready',
      'expiry_reminder',
      'something_new',
    ]) {
      test('$event with an order_id opens that order', () {
        final m = PushMessage.fromData({
          'type': 'order',
          'event': event,
          'order_id': '1201',
        });
        expect(m.orderId, 1201);
        expect(m.event, event);
        expect(m.tag, 'order-1201');
      });
    }

    test('the type doesn\'t matter: a new type still opens the order', () {
      final m = PushMessage.fromData({'type': 'promo', 'order_id': '7'});
      expect(m.orderId, 7);
    });

    test('an int order_id is accepted', () {
      expect(PushMessage.fromData({'order_id': 42}).orderId, 42);
    });

    for (final value in <Object?>[null, '', 'abc', '0', '-3', '1.5', true]) {
      test('order_id $value → no order (the tap just opens the app)', () {
        expect(PushMessage.fromData({'order_id': value}).orderId, isNull);
      });
    }

    test('no data at all → no order', () {
      final m = PushMessage.fromData(const {});
      expect(m.orderId, isNull);
      expect(m.channel, PushChannel.orders);
      expect(m.tag, isNull);
    });

    test('channels: the server\'s, else usage for data_low, else orders', () {
      expect(
        PushMessage.fromData({'event': 'data_low'}).channel,
        PushChannel.usage,
      );
      expect(
        PushMessage.fromData({'event': 'topup_ready'}).channel,
        PushChannel.orders,
      );
      expect(
        PushMessage.fromData({'event': 'new_one'}).channel,
        PushChannel.orders,
      );
      expect(
        PushMessage.fromData({
          'event': 'esim_ready',
        }, channelId: 'usage').channel,
        PushChannel.usage,
      );
      expect(
        PushMessage.fromData({
          'event': 'data_low',
        }, channelId: 'unknown').channel,
        PushChannel.usage,
      );
    });
  });

  group('local notification payload', () {
    test('round-trips', () {
      final m = PushMessage.fromData(
        {'type': 'order', 'event': 'data_low', 'order_id': '1205'},
        title: 'باقتك قرّبت تخلص',
        body: 'ضايلك 512 MB بس',
        channelId: 'usage',
        tag: 'order-1205',
      );
      expect(PushMessage.fromPayload(m.toPayload()), m);
    });

    for (final payload in [null, '', 'not json', '[1,2]', '{"data": 3}']) {
      test('"$payload" → no order', () {
        expect(PushMessage.fromPayload(payload)?.orderId, isNull);
      });
    }
  });
}
