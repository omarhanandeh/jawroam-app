// The server's time, for comparing its timestamps (an order's `created_at`)
// with "now" without trusting the phone's clock.

import 'dart:io' show HttpDate;

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Now" as the server sees it: the phone's clock plus the difference last
/// read from a response's `Date` header. Until a response arrives (and in
/// mock mode, which has no headers) it's the phone's clock.
class ServerClock {
  Duration _offset = Duration.zero;
  bool _synced = false;

  /// Whether a response's `Date` has been read.
  bool get synced => _synced;

  /// The server's time minus the phone's.
  Duration get offset => _offset;

  /// The server's time now, in UTC.
  DateTime now() => clock.now().toUtc().add(_offset);

  /// Records that the server's time is [serverNow] right now.
  void sync(DateTime serverNow) {
    _offset = serverNow.toUtc().difference(clock.now().toUtc());
    _synced = true;
  }
}

/// The app's [ServerClock]. The API client keeps it in step.
final serverClockProvider = Provider<ServerClock>((ref) => ServerClock());

/// Reads the `Date` header of every answer (errors too) into [onServerTime].
/// A missing or unreadable header changes nothing.
class ServerClockInterceptor extends Interceptor {
  ServerClockInterceptor({required this.onServerTime});

  final void Function(DateTime serverNow) onServerTime;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _read(response);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _read(err.response);
    handler.next(err);
  }

  void _read(Response<dynamic>? response) {
    final value = response?.headers.value('date');
    if (value == null) return;
    try {
      onServerTime(HttpDate.parse(value));
    } on Object {
      // Not an HTTP date: keep the last offset.
    }
  }
}
