// Checks the success fixtures: they parse with ApiResponse, cover every
// endpoint in API.md §10, and match API.md's field names and nesting.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_response.dart';

import 'fixture_files.dart';

typedef Json = Map<String, dynamic>;

// The exact keys of each shared object (API.md §2). Keys are never left out.
const userKeys = {
  'id',
  'name',
  'initials',
  'email',
  'phone',
  'phone_verified',
  'locale',
  'created_at',
};
const destinationKeys = {
  'id',
  'type',
  'code',
  'slug',
  'name',
  'name_alt',
  'flag_url',
  'image_url',
  'countries_count',
  'from_price',
  'is_popular',
};
const packageKeys = {
  'offer_id',
  'package_id',
  'type',
  'name',
  'days',
  'data_gb',
  'data_mb',
  'daily_cap',
  'price',
  'original_price',
  'best_value',
  'popular',
  'speed',
  'operators',
  'topup_supported',
  'validity_starts',
  'covered_countries_count',
};
const dailyCapKeys = {'data_gb', 'data_mb', 'after_cap', 'period'};
const orderKeys = {
  'id',
  'order_number',
  'status',
  'cancel_reason',
  'payment_method',
  'price',
  'created_at',
  'paid_at',
  'package',
  'cliq',
  'discount',
  'esim',
};
const orderPackageKeys = {
  'package_id',
  'type',
  'name',
  'data_gb',
  'data_mb',
  'days',
  'daily_cap',
  'destination',
};
const orderDestinationKeys = {'code', 'slug', 'name', 'flag_url', 'type'};
const cliqKeys = {'payment_ref', 'alias', 'amount', 'status'};
const discountKeys = {
  'coupon_code',
  'original',
  'package_discount',
  'coupon_discount',
  'payment_discount',
};
const esimKeys = {
  'iccid',
  'activated_at',
  'expires_at',
  'install',
  'usage',
  'can_top_up',
};
const installKeys = {
  'available',
  'lpa',
  'ios_install_url',
  'android_install_url',
  'qr_image_url',
  'share_url',
};
const usageKeys = {
  'used_bytes',
  'total_bytes',
  'remaining_bytes',
  'unlimited',
  'updated_at',
  'daily',
};
const methodKeys = {
  'method',
  'available',
  'unavailable_reason',
  'open_order',
  'original',
  'package_discount',
  'coupon_discount',
  'payment_discount',
  'payment_discount_percent',
  'total',
  'coupon',
};
const couponStateKeys = {'applied', 'reason', 'percentage', 'reduced_by_floor'};

const orderStatuses = {
  'awaiting_payment',
  'processing',
  'ready',
  'active',
  'expired',
  'cancelled',
  'failed',
};

/// The `data` of a success fixture (or of one variant).
Json dataOf(String name, [String? variant]) {
  var body = readFixture(name);
  if (variant != null) body = (body as Json)[variant];
  return ApiResponse.parse(body, (d) => d).data;
}

/// Every success body, with its label (`file` or `file#variant`).
Map<String, Object?> allSuccessBodies() {
  return {
    for (final name in successFixtureNames())
      if (variantFixtures.contains(name))
        for (final e in (readFixture(name) as Json).entries)
          '$name#${e.key}': e.value
      else
        name: readFixture(name),
  };
}

void expectKeys(Object? object, Set<String> keys, String where) {
  expect(object, isA<Map<String, dynamic>>(), reason: where);
  expect((object as Json).keys.toSet(), keys, reason: where);
}

/// Every `{amount, currency}` under [value]: exactly those keys, a number and
/// JOD. Any map holding `currency` must be money.
void checkMoney(Object? value, String where) {
  if (value is Map) {
    if (value.containsKey('currency')) {
      expect(value.keys.toSet(), {'amount', 'currency'}, reason: where);
      expect(value['amount'], isA<num>(), reason: where);
      expect(value['currency'], 'JOD', reason: where);
      return;
    }
    value.forEach((k, v) => checkMoney(v, '$where.$k'));
  } else if (value is List) {
    for (var i = 0; i < value.length; i++) {
      checkMoney(value[i], '$where[$i]');
    }
  }
}

double amount(Object? money) => ((money as Json)['amount'] as num).toDouble();

void checkUser(Object? user, String where) => expectKeys(user, userKeys, where);

void checkDestination(Object? d, String where) {
  expectKeys(d, destinationKeys, where);
  d as Json;
  expect(d['type'], isIn(['country', 'region', 'global']), reason: where);
  if (d['type'] == 'country') {
    expect(d['countries_count'], isNull, reason: where);
    expect(d['flag_url'], isNotNull, reason: where);
  } else {
    expect(d['countries_count'], isA<int>(), reason: where);
    expect(d['flag_url'], isNull, reason: where);
  }
}

void checkPackage(Object? p, String where) {
  expectKeys(p, packageKeys, where);
  p as Json;
  if (p['type'] == 'data') {
    expect(p['offer_id'], '${p['package_id']}', reason: where);
    expect(p['data_mb'], isA<int>(), reason: where);
    expect(p['data_gb'], closeTo((p['data_mb'] as int) / 1024, 0.005));
    expect(p['daily_cap'], isNull, reason: where);
  } else {
    expect(p['type'], 'unlimited', reason: where);
    expect(p['offer_id'], '${p['package_id']}:${p['days']}', reason: where);
    expect(p['data_gb'], isNull, reason: where);
    expect(p['data_mb'], isNull, reason: where);
    if (p['daily_cap'] != null) {
      expectKeys(p['daily_cap'], dailyCapKeys, '$where.daily_cap');
    }
  }
  expect(p['operators'], isA<List<dynamic>>(), reason: where);
  expect(
    p['validity_starts'],
    isIn([null, 'on_install', 'on_first_use']),
    reason: where,
  );
}

void checkOrder(Object? o, String where) {
  expectKeys(o, orderKeys, where);
  o as Json;
  expect(o['status'], isIn(orderStatuses), reason: where);
  expect(o['payment_method'], isIn(['cliq', 'card', 'agent']), reason: where);
  expect(
    o['cancel_reason'],
    o['status'] == 'cancelled' ? isIn(['rejected', 'cancelled']) : isNull,
    reason: where,
  );

  expectKeys(o['package'], orderPackageKeys, '$where.package');
  final destination = (o['package'] as Json)['destination'];
  expectKeys(destination, orderDestinationKeys, '$where.package.destination');

  if (o['payment_method'] == 'cliq') {
    expectKeys(o['cliq'], cliqKeys, '$where.cliq');
    final cliq = o['cliq'] as Json;
    expect(cliq['amount'], o['price'], reason: '$where: cliq.amount = price');
    expect(cliq['payment_ref'], matches(RegExp(r'^\d{6}$')), reason: where);
  } else {
    expect(o['cliq'], isNull, reason: '$where: cliq only for CliQ orders');
  }

  final discount = o['discount'];
  if (discount != null) {
    expectKeys(discount, discountKeys, '$where.discount');
    discount as Json;
    final net =
        amount(discount['original']) -
        amount(discount['package_discount']) -
        amount(discount['coupon_discount']) -
        amount(discount['payment_discount']);
    expect(net, closeTo(amount(o['price']), 0.001), reason: '$where discount');
  }

  final esim = o['esim'];
  if (['ready', 'active', 'expired'].contains(o['status'])) {
    expectKeys(esim, esimKeys, '$where.esim');
    esim as Json;
    expectKeys(esim['install'], installKeys, '$where.esim.install');
    final install = esim['install'] as Json;
    expect(install['available'], install['lpa'] != null, reason: where);
    // A real bool; never true for an expired eSIM or a daily-cap
    // (unlimited) plan (API.md §2.4).
    expect(esim['can_top_up'], isA<bool>(), reason: '$where.esim.can_top_up');
    final package = o['package'] as Json;
    if (o['status'] == 'expired' || package['type'] == 'unlimited') {
      expect(esim['can_top_up'], isFalse, reason: '$where.esim.can_top_up');
    }
    if (esim['usage'] != null) {
      expectKeys(esim['usage'], usageKeys, '$where.esim.usage');
      // Sent as null for every order for now (API.md §2.4).
      expect(
        (esim['usage'] as Json)['daily'],
        isNull,
        reason: '$where.esim.usage.daily',
      );
    }
    if (o['status'] == 'ready') {
      expect(esim['activated_at'], isNull, reason: where);
      expect(esim['expires_at'], isNull, reason: where);
    } else {
      expect(esim['activated_at'], isNotNull, reason: where);
      expect(esim['expires_at'], isNotNull, reason: where);
    }
  } else {
    expect(esim, isNull, reason: '$where: esim is null until success');
  }
}

void checkMethod(Object? m, String where) {
  expectKeys(m, methodKeys, where);
  m as Json;
  expect(m['method'], 'cliq', reason: where);
  final net =
      amount(m['original']) -
      amount(m['package_discount']) -
      amount(m['coupon_discount']) -
      amount(m['payment_discount']);
  expect(net, closeTo(amount(m['total']), 0.001), reason: '$where total');
  if (m['coupon'] != null) {
    expectKeys(m['coupon'], couponStateKeys, '$where.coupon');
  }
  // API.md §6.1: `open_order` only with `cliq_daily_limit`.
  if (m['unavailable_reason'] == 'cliq_daily_limit') {
    checkOpenOrder(m['open_order'], '$where.open_order');
  } else {
    expect(m['open_order'], isNull, reason: where);
  }
}

/// `{order_id, status}` of today's open CliQ order (API.md §6.1, §6.2).
void checkOpenOrder(Object? open, String where) {
  expectKeys(open, {'order_id', 'status'}, where);
  open as Json;
  expect(open['order_id'], isA<int>(), reason: where);
  expect(
    open['status'],
    anyOf('awaiting_payment', 'processing'),
    reason: where,
  );
}

/// The push events of API.md §6.6.
const pushEvents = {
  'esim_ready',
  'payment_reminder',
  'order_rejected',
  'order_cancelled',
  'order_failed',
  'data_low',
  'topup_ready',
};

const notificationKeys = {
  'id',
  'event',
  'title',
  'body',
  'order_id',
  'read_at',
  'created_at',
};

void checkNotification(Object? json, String where) {
  expectKeys(json, notificationKeys, where);
  final n = json! as Json;
  expect(
    n['id'],
    matches(RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$')),
  );
  expect(n['event'], isA<String>());
  expect(n['title'], isA<String>().having((s) => s.isEmpty, 'empty', false));
  expect(n['body'], isA<String>().having((s) => s.isEmpty, 'empty', false));
  expect(n['order_id'], anyOf(isNull, isA<int>()));
  expect(n['read_at'], anyOf(isNull, isA<String>()));
  expect(DateTime.tryParse(n['created_at'] as String), isNotNull);
}

void main() {
  group('every success fixture', () {
    final bodies = allSuccessBodies();

    test('there are fixtures', () => expect(bodies, isNotEmpty));

    for (final entry in bodies.entries) {
      test('${entry.key} parses with ApiResponse', () {
        final body = entry.value as Json;
        expect(body.keys.toSet(), {'status', 'message', 'data'});
        final response = ApiResponse.parse(body, (d) => d);
        expect(response.data, isA<Json>());
        checkMoney(response.data, entry.key);
      });
    }
  });

  test('every endpoint in API.md §10 has a success fixture', () {
    // Endpoint → fixture. The endpoints are read from §10 itself, so a new
    // one there fails until it's added here with its fixture.
    const fixtureFor = {
      'GET /app-config': 'app_config.json',
      'GET /auth/me': 'auth_me.json',
      'GET /home': 'home.json',
      'GET /destinations': 'destinations_country.json',
      'GET /destinations/{slug}': 'destination_country.json',
      'GET /checkout/options': 'checkout_options.json',
      'POST /orders': 'orders_create.json',
      'GET /esims/{id}': 'esim_ready.json',
      // §10's "A tapped push" row: the same endpoint (§6.6).
      'GET /esims/{order_id}': 'esim_ready.json',
      'POST /auth/login': 'auth_login.json',
      'POST /auth/register': 'auth_register.json',
      'POST /auth/otp/send': 'auth_otp_send.json',
      'POST /auth/otp/verify': 'auth_otp_verify_register.json',
      'POST /auth/reset-password': 'auth_reset_password.json',
      'POST /auth/logout': 'empty_ok.json',
      'POST /account/delete': 'empty_ok.json',
      'GET /esims': 'esims_list.json',
      'GET /tutorials': 'tutorials_install_ios.json',
      'GET /devices': 'devices.json',
      'GET /devices/check': 'devices_check_supported.json',
      'PATCH /profile': 'profile.json',
      'PATCH /settings': 'profile.json',
      'PUT /profile/password': 'empty_ok.json',
      'POST /push-tokens': 'empty_ok.json',
      'DELETE /push-tokens': 'empty_ok.json',
      'GET /notifications': 'notifications.json',
      'POST /notifications/{id}/read': 'notifications_read.json',
      'POST /notifications/read-all': 'notifications_read_all.json',
    };

    final doc = File('docs/API.md').readAsStringSync();
    final start = doc.indexOf('## 10. Screen → endpoint map');
    final end = doc.indexOf('\n## 11.', start);
    expect(start, isNonNegative);
    final section = doc.substring(start, end);
    final endpoints = {
      for (final m in RegExp(
        r'`(GET|POST|PUT|PATCH|DELETE) (/[^`?\s]*)',
      ).allMatches(section))
        '${m[1]} ${m[2]}',
    };
    expect(endpoints, isNotEmpty);

    final names = successFixtureNames().toSet();
    for (final endpoint in endpoints) {
      final fixture = fixtureFor[endpoint];
      expect(fixture, isNotNull, reason: 'no fixture mapped for $endpoint');
      expect(names, contains(fixture), reason: endpoint);
    }
  });

  group('shapes match API.md', () {
    test('User', () {
      for (final name in [
        'auth_otp_verify_register.json',
        'auth_login.json',
        'auth_reset_password.json',
        'auth_me.json',
        'profile.json',
      ]) {
        checkUser(dataOf(name)['user'], name);
      }
      expect(
        (dataOf('auth_otp_verify_register.json')['user']
            as Json)['phone_verified'],
        isTrue,
      );
      final esims = dataOf('auth_me.json')['esims'] as Json;
      expect(esims.keys.toSet(), {'total', 'awaiting_payment'});
      expect(esims['total'], isA<int>());
      expect(esims['awaiting_payment'], isA<int>());
      final notifications = dataOf('auth_me.json')['notifications'] as Json;
      expect(notifications.keys.toSet(), {'unread_count'});
      expect(notifications['unread_count'], isA<int>());
    });

    test('Destination lists', () {
      for (final type in ['country', 'region', 'global']) {
        final name = 'destinations_$type.json';
        final data = dataOf(name);
        expect(data.keys.toSet(), {'items', 'total'});
        final items = data['items'] as List;
        expect(items, isNotEmpty);
        expect(data['total'], items.length);
        for (final d in items) {
          checkDestination(d, name);
          expect((d as Json)['type'], type);
        }
      }
    });

    test('home', () {
      final data = dataOf('home.json');
      expect(data.keys.toSet(), {
        'banners',
        'popular',
        'featured_regions',
        'tabs',
      });
      final banners = (data['banners'] as List).cast<Json>();
      final types = {for (final b in banners) (b['link'] as Json)['type']};
      expect(types, {'none', 'url', 'country', 'region', 'package'});
      for (final b in banners) {
        expectKeys(b, {'id', 'title', 'image_url', 'link'}, 'banner');
        final link = b['link'] as Json;
        expectKeys(link, {'type', 'value', 'destination'}, 'banner.link');
        if (['none', 'url'].contains(link['type'])) {
          expect(link['destination'], isNull);
        } else {
          expectKeys(link['destination'], {'slug', 'type'}, 'link.destination');
        }
      }
      final popular = data['popular'] as List;
      expect(popular.length, lessThanOrEqualTo(10));
      for (final d in popular) {
        checkDestination(d, 'home.popular');
        expect((d as Json)['type'], 'country', reason: 'home.popular');
      }
      final featured = (data['featured_regions'] as List).cast<Json>();
      expect(featured.length, lessThanOrEqualTo(10));
      for (final d in featured) {
        checkDestination(d, 'home.featured_regions');
        expect(d['is_popular'], isTrue, reason: 'featured = is_featured');
      }
      expect(featured.map((d) => d['type']).toSet(), {
        'region',
        'global',
      }, reason: 'one region and one global destination');
      final tabs = data['tabs'] as Json;
      expect(tabs.keys.toSet(), {'countries', 'regions', 'global'});
      for (final t in tabs.values) {
        expectKeys(t, {'count'}, 'tabs');
      }
    });

    test('destination_country.json', () {
      final data = dataOf('destination_country.json');
      expect(data.keys.toSet(), {
        'destination',
        'covered_countries',
        'packages',
        'covering_regions',
        'filter_by',
      });
      checkDestination(data['destination'], 'destination');
      expect((data['destination'] as Json)['type'], 'country');
      // eSIM Access: chips by data amount.
      expect(data['filter_by'], 'volume');
      expect(data['covered_countries'], isEmpty);

      final packages = (data['packages'] as List).cast<Json>();
      for (final p in packages) {
        checkPackage(p, 'destination_country.packages');
      }
      expect(packages.where((p) => p['type'] == 'data'), isNotEmpty);
      expect(packages.where((p) => p['best_value'] == true), hasLength(1));
      final unlimited = packages.where((p) => p['type'] == 'unlimited');
      expect(unlimited.map((p) => p['days']), [3, 7, 14, 30]);
      for (final p in unlimited) {
        expect((p['daily_cap'] as Json)['period'], 'day');
      }

      final regions = data['covering_regions'] as List;
      expect(regions, isNotEmpty);
      for (final r in regions) {
        checkDestination(r, 'covering_regions');
        expect((r as Json)['type'], isIn(['region', 'global']));
      }
    });

    test('destination_region.json', () {
      final data = dataOf('destination_region.json');
      expect(data['filter_by'], isIn(['volume', 'days']));
      checkDestination(data['destination'], 'destination');
      expect((data['destination'] as Json)['type'], isNot('country'));
      expect(data['covering_regions'], isEmpty);
      final covered = data['covered_countries'] as List;
      expect(covered, isNotEmpty);
      for (final c in covered) {
        expectKeys(c, {'code', 'name', 'flag_url'}, 'covered_countries');
      }
      final packages = (data['packages'] as List).cast<Json>();
      for (final p in packages) {
        checkPackage(p, 'destination_region.packages');
      }
      // Roamify-style: one unlimited offer for its own duration (not one of
      // eSIM Access's 3/7/14/30 periods), capped per day (B-8.1).
      final roamify = packages.where(
        (p) =>
            p['type'] == 'unlimited' &&
            !const [3, 7, 14, 30].contains(p['days']),
      );
      expect(roamify, isNotEmpty);
      for (final p in roamify) {
        expect((p['daily_cap'] as Json)['period'], 'day');
      }
    });

    test('tutorials', () {
      const brandSlugs = ['samsung', 'xiaomi', 'honor'];
      for (final name in [
        for (final platform in ['ios', 'android'])
          for (final suffix in ['', '_en'])
            'tutorials_install_$platform$suffix.json',
        for (final brand in brandSlugs)
          for (final suffix in ['', '_en'])
            'tutorials_install_android_$brand$suffix.json',
      ]) {
        final platform = name.contains('_ios') ? 'ios' : 'android';
        final data = dataOf(name);
        expect(data.keys.toSet(), {'items', 'brands'}, reason: name);
        final items = data['items'] as List;
        expect(items, isNotEmpty);
        for (final t in items) {
          expectKeys(t, {
            'id',
            'slug',
            'title',
            'platform',
            'stage',
            'brand',
            'youtube_id',
            'body',
          }, name);
          expect((t as Json)['platform'], isIn([platform, 'all']));
          expect(t['stage'], 'install');
          final brand = t['brand'];
          if (brand != null) {
            expectKeys(brand, {'slug', 'name'}, name);
            expect(t['platform'], 'android', reason: name);
          }
        }
        final brands = data['brands'] as List;
        if (platform == 'ios') {
          expect(brands, isEmpty, reason: '$name: brands is [] on iOS');
        } else {
          expect(
            brands.map((b) => (b as Json)['slug']),
            brandSlugs,
            reason: name,
          );
          for (final b in brands) {
            expectKeys(b, {'slug', 'name'}, name);
          }
        }
        // A brand file starts with that brand's guide; the others have none.
        final first = (items.first as Json)['brand'] as Json?;
        final brandOfFile = brandSlugs
            .where((b) => name.contains('_android_$b'))
            .firstOrNull;
        expect(first?['slug'], brandOfFile, reason: name);
        // Image URLs in the bodies are absolute (API.md §3.5).
        for (final t in items) {
          for (final m in RegExp(
            r'!\[[^\]]*\]\(([^)]+)\)',
          ).allMatches((t as Json)['body'] as String)) {
            expect(Uri.parse(m[1]!).isAbsolute, isTrue, reason: name);
          }
        }
      }
    });

    test('devices and checks (§2.5, §3.6, §3.7)', () {
      const deviceKeys = {
        'id',
        'brand',
        'name',
        'search_terms',
        'esim',
        'popular',
        'note',
      };
      void checkDevice(Object? d, String where) {
        expectKeys(d, deviceKeys, where);
        final device = d! as Json;
        expectKeys(device['brand'], {'id', 'name'}, where);
        expect(device['esim'], isIn(['supported', 'unsupported', 'varies']));
        expect(device['popular'], isA<bool>(), reason: where);
        final terms = (device['search_terms'] as List).cast<String>();
        expect(terms, contains(device['name']), reason: where);
        expect(terms.toSet(), hasLength(terms.length), reason: where);
      }

      for (final suffix in ['', '_en']) {
        final name = 'devices$suffix.json';
        final data = dataOf(name);
        expectKeys(data, {'brands', 'items', 'total', 'data_version'}, name);
        final items = (data['items'] as List).cast<Json>();
        expect(data['total'], items.length, reason: name);
        for (final d in items) {
          checkDevice(d, name);
        }
        // What the mock must offer (one of each status, a popular one).
        expect(items.map((d) => d['esim']).toSet(), {
          'supported',
          'unsupported',
          'varies',
        }, reason: name);
        expect(items.where((d) => d['popular'] == true), isNotEmpty);
        // Popular first within each brand, brands in the brands' order.
        final brands = (data['brands'] as List).cast<Json>();
        for (final b in brands) {
          expectKeys(b, {'id', 'name', 'devices_count'}, name);
          final own = items.where((d) => (d['brand'] as Json)['id'] == b['id']);
          expect(b['devices_count'], own.length, reason: '$name ${b['id']}');
          final flags = own.map((d) => d['popular'] as bool).toList();
          expect(flags, [...flags]..sort((x, y) => x == y ? 0 : (x ? -1 : 1)));
        }
        expect(
          items.map((d) => (d['brand'] as Json)['id']).toSet().toList(),
          brands.map((b) => b['id']),
        );

        for (final status in [
          'supported',
          'unsupported',
          'varies',
          'unknown',
        ]) {
          final file = 'devices_check_$status$suffix.json';
          final check = dataOf(file);
          expectKeys(check, {
            'status',
            'matched_by',
            'model',
            'device',
            'note',
          }, file);
          expect(check['status'], status, reason: file);
          if (status == 'unknown') {
            expect(check['device'], isNull, reason: file);
            expect(check['matched_by'], isNull, reason: file);
            expect(check['note'], isNull, reason: file);
          } else {
            checkDevice(check['device'], file);
            expect(check['matched_by'], 'identifier', reason: file);
            // The matched device is in the list, the same in both.
            final id = (check['device'] as Json)['id'];
            expect(items.singleWhere((d) => d['id'] == id), check['device']);
          }
        }
      }
      // Device names are Latin in both languages; brands are localised.
      expect(
        (dataOf('devices.json')['items'] as List).map(
          (d) => (d as Json)['name'],
        ),
        (dataOf('devices_en.json')['items'] as List).map(
          (d) => (d as Json)['name'],
        ),
      );
    });

    test('auth bodies', () {
      expect(dataOf('auth_register.json').keys.toSet(), {
        'phone',
        'whatsapp_available',
      });
      expect(dataOf('auth_otp_send.json').keys.toSet(), {
        'phone',
        'channel',
        'expires_in',
        'resend_cooldown',
        'sends_remaining',
        'blocked_until',
      });
      expect(dataOf('auth_otp_send.json')['blocked_until'], isNull);
      for (final name in [
        'auth_otp_verify_register.json',
        'auth_login.json',
        'auth_reset_password.json',
      ]) {
        expect(dataOf(name).keys.toSet(), {'token', 'user'}, reason: name);
      }
      expect(dataOf('auth_otp_verify_reset.json').keys.toSet(), {
        'reset_token',
        'expires_in',
      });
      expect(dataOf('empty_ok.json'), isEmpty);
    });

    void checkOptions(Json data, String where) {
      expect(data.keys.toSet(), {
        'package',
        'destination',
        'methods',
        'coupon',
        'contact',
      }, reason: where);
      checkPackage(data['package'], '$where.package');
      expectKeys(data['destination'], {
        'slug',
        'type',
        'name',
        'name_alt',
        'flag_url',
      }, '$where.destination');
      final methods = data['methods'] as List;
      expect(methods, hasLength(1), reason: 'MVP: only cliq');
      checkMethod(methods.single, '$where.methods[0]');
      expectKeys(data['contact'], {'phone'}, '$where.contact');
    }

    test('checkout_options.json', () {
      final data = dataOf('checkout_options.json');
      checkOptions(data, 'checkout_options');
      final m = (data['methods'] as List).single as Json;
      expect(m['available'], isTrue);
      expect(m['unavailable_reason'], isNull);
      expect(m['coupon'], isNull);
      expect(data['coupon'], isNull);
    });

    test('checkout_options_unavailable.json: one variant per reason', () {
      const reasons = {
        'cliq_unavailable',
        'cliq_jordan_only',
        'cliq_jordan_package',
        'package_not_supported',
        'cliq_disabled',
        'cliq_daily_limit',
      };
      const name = 'checkout_options_unavailable.json';
      final variants = (readFixture(name) as Json).keys.toSet();
      expect(variants, reasons);
      for (final reason in reasons) {
        final data = dataOf(name, reason);
        checkOptions(data, '$name#$reason');
        final m = (data['methods'] as List).single as Json;
        expect(m['available'], isFalse);
        expect(m['unavailable_reason'], reason);
      }
    });

    test('checkout_options_coupon.json: applied and every API.md reason', () {
      // The coupon reasons table in API.md §6.1: rows `| \`coupon_…\` |`.
      final doc = File('docs/API.md').readAsStringSync();
      final start = doc.indexOf('**Coupon reasons.**');
      expect(start, isNonNegative);
      final table = doc.substring(start, doc.indexOf('**Errors:**', start));
      final reasons = {
        for (final m in RegExp(
          r'^\| `(coupon_[a-z_]+)` \|',
          multiLine: true,
        ).allMatches(table))
          m[1]!,
      };
      expect(reasons, contains('coupon_package_offer_better'));

      const name = 'checkout_options_coupon.json';
      final variants = (readFixture(name) as Json).keys.toSet();
      expect(variants, {'applied', ...reasons});

      for (final variant in variants) {
        final data = dataOf(name, variant);
        checkOptions(data, '$name#$variant');
        expectKeys(data['coupon'], {'code'}, '$name#$variant.coupon');
        final coupon =
            ((data['methods'] as List).single as Json)['coupon'] as Json;
        if (variant == 'applied') {
          expect(coupon['applied'], isTrue);
          expect(coupon['reason'], isNull);
        } else {
          expect(coupon['applied'], isFalse);
          expect(coupon['reason'], variant);
        }
      }
    });

    test('orders: every Order', () {
      final orders = <String, Object?>{
        'orders_create.json': dataOf('orders_create.json')['order'],
        'orders_create_coupon.json': dataOf(
          'orders_create_coupon.json',
        )['order'],
        for (final name in successFixtureNames())
          if (name.startsWith('esim_')) name: dataOf(name)['order'],
      };
      for (final name in ['esims_list.json', 'esims_list_page2.json']) {
        final items = dataOf(name)['items'] as List;
        for (var i = 0; i < items.length; i++) {
          orders['$name[$i]'] = items[i];
        }
      }
      for (final e in orders.entries) {
        checkOrder(e.value, e.key);
      }
    });

    test('order fixtures per state', () {
      Json order(String state) => dataOf('esim_$state.json')['order'] as Json;
      Json? esim(String state) => order(state)['esim'] as Json?;

      expect(order('awaiting_payment')['status'], 'awaiting_payment');
      expect((order('awaiting_payment')['cliq'] as Json)['status'], 'pending');
      expect(order('processing')['status'], 'processing');
      expect(order('ready')['status'], 'ready');
      expect(order('ready')['discount'], isNull);
      expect((esim('ready')!['install'] as Json)['available'], isTrue);
      expect(order('ready_preparing')['status'], 'ready');
      expect(
        (esim('ready_preparing')!['install'] as Json)['available'],
        isFalse,
      );

      final activeData = order('active_data');
      expect(activeData['status'], 'active');
      final discount = activeData['discount'] as Json;
      expect(discount['coupon_code'], isNotNull);
      expect(amount(discount['package_discount']), 0);
      expect(amount(discount['coupon_discount']), greaterThan(0));
      final usage = esim('active_data')!['usage'] as Json;
      expect(usage['unlimited'], isFalse);
      expect(
        usage['remaining_bytes'],
        (usage['total_bytes'] as int) - (usage['used_bytes'] as int),
      );

      // One eSIM can be topped up (on WhatsApp, v1), the others can't.
      expect(esim('active_data')!['can_top_up'], isTrue);
      expect(esim('active_no_usage')!['can_top_up'], isFalse);

      expect(order('active_unlimited')['status'], 'active');
      final unlimited = esim('active_unlimited')!['usage'] as Json;
      expect(unlimited['unlimited'], isTrue);
      expect(unlimited['total_bytes'], isNull);
      expect(unlimited['remaining_bytes'], isNull);

      expect(order('active_no_usage')['status'], 'active');
      expect(esim('active_no_usage')!['usage'], isNull);
      expect(order('expired')['status'], 'expired');
      expect(order('cancelled')['status'], 'cancelled');
      expect(order('cancelled')['cancel_reason'], 'rejected');
      expect(order('failed')['status'], 'failed');
      expect(order('agent')['payment_method'], 'agent');
      expect(order('agent')['cliq'], isNull);
      expect(order('agent')['status'], 'active');

      final ids = {
        for (final name in successFixtureNames())
          if (name.startsWith('esim_')) (dataOf(name)['order'] as Json)['id'],
      };
      expect(ids, hasLength(11), reason: 'one distinct id per state fixture');
    });

    test('esims lists', () {
      final page1 = dataOf('esims_list.json');
      expect(page1.keys.toSet(), {'items', 'pagination'});
      final pagination = page1['pagination'] as Json;
      expect(pagination.keys.toSet(), {
        'page',
        'per_page',
        'total',
        'has_more',
      });
      expect(pagination['page'], 1);
      expect(pagination['has_more'], isTrue);

      final items = (page1['items'] as List).cast<Json>();
      expect(items.any((o) => o['discount'] == null), isTrue);
      expect(
        items.any(
          (o) =>
              o['discount'] != null &&
              (o['discount'] as Json)['coupon_code'] != null,
        ),
        isTrue,
      );

      final page2 = dataOf('esims_list_page2.json');
      expect((page2['pagination'] as Json)['page'], 2);
      expect((page2['pagination'] as Json)['has_more'], isFalse);
      final total =
          (page1['items'] as List).length + (page2['items'] as List).length;
      expect(pagination['total'], total);

      final empty = dataOf('esims_empty.json');
      expect(empty['items'], isEmpty);
      expect((empty['pagination'] as Json)['total'], 0);
    });

    test('orders_create', () {
      final plain = dataOf('orders_create.json')['order'] as Json;
      expect(plain['status'], 'awaiting_payment');
      expect(plain['cliq'], isNotNull);

      final withCoupon = dataOf('orders_create_coupon.json')['order'] as Json;
      expect(withCoupon['status'], 'awaiting_payment');
      expect((withCoupon['discount'] as Json)['coupon_code'], 'SAVE10');
      // The order's total is what checkout/options showed for the code.
      final applied =
          ((dataOf('checkout_options_coupon.json', 'applied')['methods']
                      as List)
                  .single
              as Json);
      expect(withCoupon['price'], applied['total']);
    });

    test('notifications inbox (§5.7–5.9)', () {
      const pages = [
        'notifications.json',
        'notifications_page2.json',
        'notifications_en.json',
        'notifications_page2_en.json',
        'notifications_empty.json',
      ];
      final all = <String, Json>{};
      for (final name in pages) {
        final data = dataOf(name);
        expect(data.keys.toSet(), {'items', 'pagination', 'unread_count'});
        expectKeys(data['pagination'], {
          'page',
          'per_page',
          'total',
          'has_more',
        }, name);
        for (final item in (data['items'] as List).cast<Json>()) {
          checkNotification(item, name);
          if (!name.endsWith('_en.json')) all[item['id'] as String] = item;
        }
      }
      // Newest first, across both pages.
      final times = [
        for (final n in all.values) DateTime.parse(n['created_at'] as String),
      ];
      for (var i = 1; i < times.length; i++) {
        expect(times[i].isAfter(times[i - 1]), isFalse);
      }
      // `unread_count` counts every page.
      final unread = all.values.where((n) => n['read_at'] == null).length;
      expect(dataOf('notifications.json')['unread_count'], unread);
      expect(dataOf('notifications_empty.json')['unread_count'], 0);
      // The seven push events (§6.6) are there, and an event this app
      // version doesn't know, and an entry without an order.
      final events = {for (final n in all.values) n['event']};
      expect(events, containsAll(['esim_ready', 'data_low', 'topup_ready']));
      expect(events.difference(pushEvents), isNotEmpty);
      expect(all.values.where((n) => n['order_id'] == null), isNotEmpty);
      // The English files are the same entries in English.
      for (final (ar, en) in [
        ('notifications.json', 'notifications_en.json'),
        ('notifications_page2.json', 'notifications_page2_en.json'),
      ]) {
        final a = (dataOf(ar)['items'] as List).cast<Json>();
        final e = (dataOf(en)['items'] as List).cast<Json>();
        expect([for (final n in e) n['id']], [for (final n in a) n['id']]);
        for (var i = 0; i < a.length; i++) {
          expect(e[i]['title'], isNot(a[i]['title']));
        }
      }

      final read = dataOf('notifications_read.json');
      expect(read.keys.toSet(), {'notification', 'unread_count'});
      checkNotification(read['notification'], 'notifications_read.json');
      expect((read['notification'] as Json)['read_at'], isA<String>());
      expect(dataOf('notifications_read_all.json'), {'unread_count': 0});
    });

    test('app_config.json', () {
      final data = dataOf('app_config.json');
      expect(data.keys.toSet(), {
        'min_app_version',
        'latest_app_version',
        'store_urls',
        'features',
        'links',
        'legal',
        'support',
      });
      expect(data['features'], {
        'card_payment': false,
        'saved_cards': false,
        'push_notifications': false,
        'notifications_inbox': false,
      });
      expect((data['links'] as Json)['devices_url'], isA<String>());
      expectKeys(data['support'], {
        'whatsapp_number',
        'whatsapp_url',
        'email',
      }, 'support');
      expectKeys(data['legal'], {
        'terms_url',
        'privacy_url',
        'terms_version',
        'privacy_version',
      }, 'legal');
    });
  });
}
