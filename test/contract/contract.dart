// The contract-test harness (T-R.1): each real Dio repository is run against
// the API.md fixtures in `assets/mock_api/` through a mocked Dio adapter.
//
// A repository's contract lists its endpoints. For each endpoint it says
// which success fixtures the server answers with (and with which HTTP
// status), and which endpoint-specific error codes API.md lists for it. The
// harness then checks that:
//
// - every success fixture (every variant of a variant file) parses, through
//   the real `createApiDio` stack, into the right domain object;
// - every error fixture for the endpoint, plus every common code of §1.7,
//   comes out as an `ApiException` with the fixture's code, status, message,
//   field errors and data.
//
// `coverage_test.dart` checks the contracts themselves against the fixture
// folder and API.md, so a new fixture, error code or endpoint fails there
// until a contract covers it.

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';

import '../core/network/dio_client_test.dart' show FakeAdapter, testClient;
import '../mock_api/fixture_files.dart';

const String contractBaseUrl = 'https://api.test/api/v1/mobile';

/// The common error codes of API.md §1.7, which any endpoint can return.
const Set<String> commonErrorCodes = {
  'unauthenticated',
  'account_suspended',
  'forbidden',
  'not_found',
  'validation_failed',
  'invalid_client',
  'update_required',
  'too_many_requests',
  'server_error',
  'maintenance',
};

/// One success response: `fixture` (or one `variant` of it), sent with
/// `status`.
class SuccessCase {
  const SuccessCase(this.fixture, {this.variant, this.status = 200});

  final String fixture;
  final String? variant;
  final int status;

  String get label => variant == null ? fixture : '$fixture [$variant]';

  /// The decoded response body.
  Map<String, dynamic> get body {
    final json = readFixture(fixture) as Map<String, dynamic>;
    return (variant == null ? json : json[variant]) as Map<String, dynamic>;
  }

  /// The body's `data`.
  Map<String, dynamic> get data => body['data'] as Map<String, dynamic>;

  /// One case per variant of a variant file (`fixture_files.dart`).
  static List<SuccessCase> variantsOf(String fixture, {int status = 200}) {
    final json = readFixture(fixture) as Map<String, dynamic>;
    return [
      for (final key in json.keys)
        SuccessCase(fixture, variant: key, status: status),
    ];
  }
}

/// One endpoint of a repository.
class EndpointContract<R> {
  const EndpointContract({
    required this.method,
    required this.path,
    required this.call,
    required this.successes,
    required this.verify,
    this.errors = const {},
    this.errorCall,
  });

  /// As in the API.md heading, for example `GET` and `/esims/{id}`.
  final String method;
  final String path;

  /// Calls the repository for a success case. It may pick its inputs from
  /// the case (an order id, a tutorial platform).
  final Future<Object?> Function(R repo, SuccessCase c) call;

  /// Calls the repository for an error case. Defaults to [call] with the
  /// first success case.
  final Future<Object?> Function(R repo)? errorCall;

  final List<SuccessCase> successes;

  /// Checks the parsed result against the case's fixture.
  final void Function(Object? result, SuccessCase c) verify;

  /// The endpoint-specific error codes API.md lists for this endpoint (the
  /// §1.7 codes are always added).
  final Set<String> errors;

  String get name => '$method $path';

  /// Every error code checked for this endpoint.
  Set<String> get allErrors => {...errors, ...commonErrorCodes};

  /// `/esims/{id}` → a pattern for the request path.
  RegExp get pathPattern {
    final pattern = path
        .split('/')
        .map((s) => s.startsWith('{') ? '[^/]+' : RegExp.escape(s))
        .join('/');
    final base = RegExp.escape(Uri.parse(contractBaseUrl).path);
    return RegExp('^$base$pattern\$');
  }
}

/// The contract of one Dio repository.
class RepositoryContract<R> {
  const RepositoryContract({
    required this.name,
    required this.build,
    required this.endpoints,
    this.signedIn = true,
  });

  final String name;
  final R Function(Dio dio) build;
  final List<EndpointContract<R>> endpoints;

  /// Whether calls carry a token (🔒 endpoints).
  final bool signedIn;
}

/// Reads `errors/<code>.json` as (HTTP status, body).
(int, Map<String, dynamic>) errorFixture(String code) {
  final json = readFixture('errors/$code.json') as Map<String, dynamic>;
  return (json['http_status'] as int, json['body'] as Map<String, dynamic>);
}

/// Registers the tests of [contract].
void runContract<R>(RepositoryContract<R> contract) {
  group(contract.name, () {
    late FakeAdapter adapter;
    late R repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = contract.build(
        createApiDio(
          baseUrl: contractBaseUrl,
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => contract.signedIn ? '1|token' : null,
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    void expectRequest(EndpointContract<R> endpoint) {
      final request = adapter.requests.single;
      expect(request.method, endpoint.method);
      expect(request.uri.path, matches(endpoint.pathPattern));
    }

    for (final endpoint in contract.endpoints) {
      group(endpoint.name, () {
        for (final c in endpoint.successes) {
          test('parses ${c.label} (${c.status})', () async {
            adapter.reply(c.status, c.body);
            final result = await endpoint.call(repo, c);
            expectRequest(endpoint);
            endpoint.verify(result, c);
          });
        }

        final codes = endpoint.allErrors.toList()..sort();
        for (final code in codes) {
          test('maps $code', () async {
            final (status, body) = errorFixture(code);
            adapter.reply(status, body);
            final call =
                endpoint.errorCall ??
                (R r) => endpoint.call(r, endpoint.successes.first);
            Object? thrown;
            try {
              await call(repo);
            } on Object catch (e) {
              thrown = e;
            }
            expectRequest(endpoint);
            expect(thrown, isA<ApiException>(), reason: 'no ApiException');
            final e = thrown! as ApiException;
            expect(e.errorCode, code);
            expect(e.statusCode, status);
            expect(e.message, body['message']);
            expect(e.data, body['data']);
            final errors = body['errors'] as Map<String, dynamic>?;
            expect(e.errors.keys.toSet(), errors?.keys.toSet() ?? <String>{});
          });
        }
      });
    }
  });
}
