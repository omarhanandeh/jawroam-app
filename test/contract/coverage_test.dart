// Checks the contracts against the fixture folder and API.md: every endpoint
// in API.md §3–6 has a contract with the error codes its section lists, every
// success fixture is parsed by some contract, and every error fixture is
// mapped by some contract.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../mock_api/error_fixtures_test.dart' show errorCodesInApiDoc;
import '../mock_api/fixture_files.dart';
import 'account_contract_test.dart' show accountContract;
import 'app_config_contract_test.dart' show appConfigContract;
import 'auth_contract_test.dart' show authContract;
import 'catalogue_contract_test.dart' show catalogueContract;
import 'checkout_contract_test.dart' show checkoutContract;
import 'contract.dart';
import 'devices_contract_test.dart' show devicesContract;
import 'notifications_contract_test.dart' show notificationsContract;
import 'orders_contract_test.dart' show ordersContract;
import 'push_tokens_contract_test.dart' show pushTokensContract;
import 'tutorials_contract_test.dart' show tutorialsContract;

/// `METHOD /path` → the error codes in its API.md section.
Map<String, Set<String>> endpointErrorsInApiDoc(String doc) {
  final heading = RegExp(r'^### \d+\.\d+ `(GET|POST|PUT|PATCH|DELETE) (\S+)`');
  final sections = <String, Set<String>>{};
  String? current;
  final buffer = StringBuffer();

  void flush() {
    if (current != null) {
      sections[current] = errorCodesInApiDoc(buffer.toString()).keys.toSet();
    }
    buffer.clear();
  }

  for (final line in doc.split('\n')) {
    if (line.startsWith('## ') || line.startsWith('### ')) {
      flush();
      final m = heading.firstMatch(line);
      current = m == null ? null : '${m[1]} ${m[2]}';
    }
    buffer.writeln(line);
  }
  flush();
  return sections;
}

final List<RepositoryContract<Object?>> allContracts = [
  appConfigContract,
  catalogueContract,
  tutorialsContract,
  devicesContract,
  authContract,
  accountContract,
  checkoutContract,
  ordersContract,
  pushTokensContract,
  notificationsContract,
].cast();

void main() {
  final doc = File('docs/API.md').readAsStringSync();
  final documented = endpointErrorsInApiDoc(doc);
  final endpoints = {
    for (final c in allContracts)
      for (final e in c.endpoints) e.name: e,
  };

  test('API.md parsing finds every endpoint', () {
    expect(documented.length, greaterThanOrEqualTo(20));
    expect(documented['POST /auth/otp/send'], contains('otp_cooldown'));
    expect(documented['POST /orders'], contains('cliq_daily_limit'));
  });

  test('every API.md endpoint has a contract, and only those', () {
    expect(endpoints.keys.toSet(), documented.keys.toSet());
  });

  test("each contract lists its section's error codes", () {
    for (final MapEntry(key: name, value: codes) in documented.entries) {
      final endpoint = endpoints[name];
      if (endpoint == null) continue; // Reported above.
      expect(
        endpoint.errors.difference(commonErrorCodes),
        codes.difference(commonErrorCodes),
        reason: name,
      );
    }
  });

  test('every success fixture and variant is parsed by a contract', () {
    final covered = <String>{
      for (final e in endpoints.values)
        for (final c in e.successes) c.label,
    };
    final expected = <String>{
      for (final name in successFixtureNames())
        if (variantFixtures.contains(name))
          for (final c in SuccessCase.variantsOf(name)) c.label
        else
          name,
    };
    expect(expected.difference(covered), isEmpty, reason: 'not covered');
    expect(covered.difference(expected), isEmpty, reason: 'no such fixture');
  });

  test('every error fixture is mapped by a contract', () {
    final covered = {for (final e in endpoints.values) ...e.allErrors};
    final fixtures = {
      for (final name in errorFixtureNames()) name.replaceAll('.json', ''),
    };
    expect(fixtures.difference(covered), isEmpty, reason: 'not covered');
    expect(covered.difference(fixtures), isEmpty, reason: 'no fixture');
  });

  test('success statuses match API.md', () {
    // The two 201s of API.md (§4.3 register, §6.2).
    final created = {
      for (final e in endpoints.values)
        for (final c in e.successes)
          if (c.status == 201) c.label,
    };
    expect(created, {
      'auth_otp_verify_register.json',
      'orders_create.json',
      'orders_create_coupon.json',
    });
  });
}
