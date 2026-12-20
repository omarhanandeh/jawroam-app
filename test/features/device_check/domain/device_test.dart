import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/search_text.dart';
import 'package:jawroam_app/features/device_check/domain/device.dart';

Map<String, dynamic> _row({
  String id = 'apple-iphone-15-pro',
  String brand = 'apple',
  String brandName = 'أبل',
  String name = 'iPhone 15 Pro',
  List<String> terms = const ['iPhone 15 Pro', 'آيفون 15 برو', 'Apple', 'أبل'],
  Object? esim = 'supported',
  bool popular = false,
  String? note,
}) => {
  'id': id,
  'brand': {'id': brand, 'name': brandName},
  'name': name,
  'search_terms': terms,
  'esim': esim,
  'popular': popular,
  'note': note,
};

void main() {
  group('CatalogDevice', () {
    test('reads §2.5 and writes it back', () {
      final json = _row(note: 'China note', popular: true);
      final device = CatalogDevice.fromJson(json);
      expect(device.name, 'iPhone 15 Pro');
      expect(device.brandName, 'أبل');
      expect(device.esim, DeviceEsim.supported);
      expect(device.popular, isTrue);
      expect(device.note, 'China note');
      expect(device.toJson(), json);
    });

    test('rejects a row without id, name, brand or a known esim', () {
      for (final bad in [
        _row(id: ''),
        _row(name: ' '),
        {..._row(), 'brand': null},
        _row(esim: 'maybe'),
      ]) {
        expect(() => CatalogDevice.fromJson(bad), throwsFormatException);
      }
    });

    group('matches', () {
      final device = CatalogDevice.fromJson(_row());
      bool m(String q) => device.matches(foldSearchText(q));

      test('the Latin name, any case, any word order of the words', () {
        expect(m('iphone 15'), isTrue);
        expect(m('15 PRO'), isTrue);
        expect(m('iphone 16'), isFalse);
      });

      test('the Arabic name with spelling variants and digits', () {
        expect(m('ايفون 15'), isTrue);
        expect(m('آيفون ١٥ برو'), isTrue);
      });

      test('the brand in both languages', () {
        expect(m('apple'), isTrue);
        expect(m('ابل'), isTrue);
      });

      test('the name without spaces (s24ultra)', () {
        expect(m('iphone15pro'), isTrue);
      });

      test('an empty query matches', () => expect(device.matches(''), isTrue));
    });
  });

  group('DeviceCatalog', () {
    test('skips bad rows and brands without devices', () {
      final catalog = DeviceCatalog.fromJson({
        'brands': [
          {'id': 'apple', 'name': 'أبل', 'devices_count': 1},
          {'id': 'sony', 'name': 'سوني', 'devices_count': 0},
          {'id': ''},
        ],
        'items': [_row(), _row(esim: 'nope'), 'junk'],
        'total': 3,
        'data_version': 'v1',
      });
      expect(catalog.items.map((d) => d.id), ['apple-iphone-15-pro']);
      expect(catalog.brands.map((b) => b.id), ['apple']);
      expect(catalog.dataVersion, 'v1');
      expect(catalog.byId('apple-iphone-15-pro')?.name, 'iPhone 15 Pro');
      expect(catalog.byId('nope'), isNull);
    });
  });

  group('DeviceCheckResult', () {
    test('reads a match and writes it back', () {
      final json = {
        'status': 'varies',
        'matched_by': 'identifier',
        'model': 'SM-A356E',
        'device': _row(esim: 'varies'),
        'note': 'Depends on the region.',
      };
      final result = DeviceCheckResult.fromJson(json);
      expect(result.status, DeviceCheckStatus.varies);
      expect(result.model, 'SM-A356E');
      expect(result.device?.id, 'apple-iphone-15-pro');
      expect(result.note, 'Depends on the region.');
      expect(result.toJson(), json);
    });

    test('a status without a readable device is unknown', () {
      final result = DeviceCheckResult.fromJson({
        'status': 'supported',
        'model': 'X1',
        'device': {'id': 'x'},
      });
      expect(result.status, DeviceCheckStatus.unknown);
      expect(result.model, 'X1');
      expect(result.device, isNull);
    });

    test('a new status is unknown', () {
      expect(DeviceCheckStatus.parse('maybe'), DeviceCheckStatus.unknown);
    });
  });
}
