// Checks the error fixtures against docs/API.md itself: every `error_code`
// that API.md gives an HTTP status needs `errors/<code>.json` with that
// status. A code added to API.md fails here until its fixture exists.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';

import 'fixture_files.dart';

/// `error_code` → HTTP statuses, from API.md's error tables
/// (`| 409 | \`phone_taken\` |`) and `**Errors:**` lines
/// (`404 \`destination_not_found\``).
Map<String, Set<int>> errorCodesInApiDoc(String doc) {
  final codes = <String, Set<int>>{};
  void add(String status, String code) =>
      codes.putIfAbsent(code, () => {}).add(int.parse(status));

  final tableRow = RegExp(r'^\|\s*(\d{3})\s*\|\s*`([a-z_]+)`\s*\|');
  final inline = RegExp(r'(\d{3}) `([a-z_]+)`');
  for (final line in doc.split('\n')) {
    final row = tableRow.firstMatch(line);
    if (row != null) add(row[1]!, row[2]!);
    if (line.startsWith('**Errors:**')) {
      for (final m in inline.allMatches(line)) {
        add(m[1]!, m[2]!);
      }
    }
  }
  return codes;
}

void main() {
  final doc = File('docs/API.md').readAsStringSync();
  final documented = errorCodesInApiDoc(doc);
  final fixtures = errorFixtureNames().toSet();

  test('API.md parsing finds the error tables and Errors lines', () {
    // A sanity check on the parser, from each kind of source.
    expect(documented['unauthenticated'], {401}); // §1.7 table
    expect(documented['destination_not_found'], {404}); // **Errors:** line
    expect(documented['otp_cooldown'], {429}); // §4.2 table
    expect(documented['account_has_open_orders'], {409}); // **Errors:** line
    expect(documented.length, greaterThanOrEqualTo(40));
  });

  test('each code has one HTTP status in API.md', () {
    final ambiguous = {
      for (final e in documented.entries)
        if (e.value.length > 1) e.key: e.value,
    };
    expect(ambiguous, isEmpty);
  });

  test('every error_code in API.md has a fixture', () {
    final missing = [
      for (final code in documented.keys)
        if (!fixtures.contains('$code.json')) code,
    ]..sort();
    expect(missing, isEmpty, reason: 'add assets/mock_api/errors/<code>.json');
  });

  test('every error fixture is documented in API.md', () {
    final extra = [
      for (final name in fixtures)
        if (!documented.containsKey(name.replaceAll('.json', ''))) name,
    ];
    expect(extra, isEmpty);
  });

  for (final name in fixtures) {
    final code = name.replaceAll('.json', '');
    test('errors/$name', () {
      final json = readFixture('errors/$name') as Map<String, dynamic>;
      expect(json.keys.toSet(), {'http_status', 'body'});
      final status = json['http_status'] as int;
      final body = json['body'] as Map<String, dynamic>;

      if (documented.containsKey(code)) {
        expect(status, documented[code]!.single, reason: 'status in API.md');
      }

      expect(body['status'], isFalse);
      expect(body['error_code'], code);
      expect(body['message'], isA<String>());
      expect((body['message'] as String).isNotEmpty, isTrue);
      // `errors` only with validation_failed (API.md §1.2).
      expect(body.containsKey('errors'), code == 'validation_failed');

      final e = ApiException.fromResponse(statusCode: status, body: body);
      expect(e.errorCode, code);
      expect(e.statusCode, status);
      expect(e.message, body['message']);
    });
  }

  test('data carried by the codes that document it', () {
    ApiException load(String code) {
      final json = readFixture('errors/$code.json') as Map<String, dynamic>;
      return ApiException.fromResponse(
        statusCode: json['http_status'] as int,
        body: json['body'],
      );
    }

    expect(load('otp_cooldown').dataInt('resend_cooldown'), 42);
    expect(load('otp_cooldown').data!.containsKey('blocked_until'), isTrue);
    expect(load('otp_blocked').dataDateTime('blocked_until'), isNotNull);
    expect(load('otp_blocked').data!['resend_cooldown'], isNull);
    expect(load('otp_invalid').dataInt('attempts_remaining'), 3);
    expect(load('too_many_attempts').retryAfter, 900);
    expect(load('too_many_requests').retryAfter, isNotNull);
    expect(load('validation_failed').fieldError('phone'), isNotNull);
    // API.md §6.2: today's open CliQ order, both keys always there.
    expect(load('cliq_daily_limit').data, {
      'order_id': 1201,
      'status': 'awaiting_payment',
    });
    final open = load('account_has_open_orders').data!['open_orders'] as List;
    expect((open.single as Map).keys, ['id', 'order_number', 'status']);
  });
}
