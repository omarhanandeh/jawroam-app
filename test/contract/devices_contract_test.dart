// DioDevicesRepository against the API.md fixtures (§3.6, §3.7), plus the
// list's ETag / If-None-Match / 304.

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/dio_provider.dart';
import 'package:jawroam_app/features/device_check/data/devices_repository.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';

import '../core/network/dio_client_test.dart' show FakeAdapter, testClient;
import '../mock_api/fixture_files.dart';
import 'contract.dart';

void _verifyDevice(CatalogDevice device, Map<String, dynamic> row) {
  final brand = row['brand'] as Map<String, dynamic>;
  expect(device.id, row['id']);
  expect(device.brandId, brand['id']);
  expect(device.brandName, brand['name']);
  expect(device.name, row['name']);
  expect(device.searchTerms, row['search_terms']);
  expect(device.esim.wire, row['esim']);
  expect(device.popular, row['popular']);
  expect(device.note, row['note']);
}

const _checks = ['supported', 'unsupported', 'varies', 'unknown'];

final devicesContract = RepositoryContract<DioDevicesRepository>(
  name: 'DioDevicesRepository',
  build: DioDevicesRepository.new,
  signedIn: false,
  endpoints: [
    EndpointContract(
      method: 'GET',
      path: '/devices',
      call: (repo, c) => repo.fetchDevices(),
      successes: const [
        SuccessCase('devices.json'),
        SuccessCase('devices_en.json'),
      ],
      verify: (result, c) {
        final fetch = result! as DevicesFetch;
        final catalog = fetch.catalog!;
        expect(fetch.data, c.data, reason: 'data is kept as received');
        final rows = (c.data['items'] as List).cast<Map<String, dynamic>>();
        expect(catalog.items, hasLength(rows.length), reason: 'a row dropped');
        for (final (i, row) in rows.indexed) {
          _verifyDevice(catalog.items[i], row);
        }
        final brands = (c.data['brands'] as List).cast<Map<String, dynamic>>();
        expect(catalog.brands.map((b) => b.id), brands.map((b) => b['id']));
        expect(catalog.brands.map((b) => b.name), brands.map((b) => b['name']));
        expect(catalog.dataVersion, c.data['data_version']);
      },
    ),
    EndpointContract(
      method: 'GET',
      path: '/devices/check',
      call: (repo, c) => repo.check(
        platform: 'android',
        model: 'SM-A145F',
        manufacturer: 'samsung',
      ),
      successes: [
        for (final status in _checks) ...[
          SuccessCase('devices_check_$status.json'),
          SuccessCase('devices_check_${status}_en.json'),
        ],
      ],
      verify: (result, c) {
        final check = result! as DeviceCheckResult;
        expect(check.status.wire, c.data['status']);
        expect(check.model, c.data['model']);
        expect(check.note, c.data['note']);
        final device = c.data['device'] as Map<String, dynamic>?;
        if (device == null) {
          expect(check.device, isNull);
        } else {
          _verifyDevice(check.device!, device);
        }
      },
    ),
  ],
);

void main() {
  runContract(devicesContract);

  group('DioDevicesRepository HTTP details', () {
    late FakeAdapter adapter;
    late DioDevicesRepository repo;

    setUp(() {
      adapter = FakeAdapter();
      repo = DioDevicesRepository(
        createApiDio(
          baseUrl: contractBaseUrl,
          clientInfo: testClient,
          languageCode: () => 'ar',
          token: () => null,
          onSignedOut: (_, _) {},
          onUpdateRequired: () {},
          adapter: adapter,
        ),
      );
    });

    test('keeps the ETag and sends it back as If-None-Match', () async {
      final body = readFixture('devices.json')! as Map<String, dynamic>;
      adapter.reply(
        200,
        body,
        headers: {
          'etag': ['"abc123"'],
        },
      );
      final first = await repo.fetchDevices();
      expect(first.etag, '"abc123"');
      expect(first.notModified, isFalse);
      expect(adapter.requests.single.headers['If-None-Match'], isNull);

      adapter.reply(304, '');
      final second = await repo.fetchDevices(etag: first.etag);
      expect(second.notModified, isTrue);
      expect(second.catalog, isNull);
      expect(adapter.requests.last.headers['If-None-Match'], '"abc123"');
    });

    test('sends platform, model and manufacturer to the check', () async {
      adapter.reply(
        200,
        readFixture('devices_check_unknown.json')! as Map<String, dynamic>,
      );
      final result = await repo.check(
        platform: 'android',
        model: '23049PCD8G',
        manufacturer: 'Xiaomi',
      );
      expect(result.status, DeviceCheckStatus.unknown);
      expect(result.device, isNull);
      final query = adapter.requests.single.uri.queryParameters;
      expect(query, {
        'platform': 'android',
        'model': '23049PCD8G',
        'manufacturer': 'Xiaomi',
      });
    });
  });
}
