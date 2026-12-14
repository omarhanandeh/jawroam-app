import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/mock/mock_delay.dart';
import 'package:jawroam_app/core/mock/mock_fixtures.dart';
import 'package:jawroam_app/core/network/api_exception.dart';

/// A minimal mock repository, written the way feature mocks will be.
class MockHomeRepository {
  MockHomeRepository(this._fixtures);

  final MockFixtures _fixtures;

  Future<int> bannerCount() =>
      _fixtures.data('home.json', (d) => (d['banners'] as List).length);

  Future<int> failing() => _fixtures.fail(ApiErrorCode.maintenance);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = MockFixtures();

  test('the delay is zero in tests', () {
    expect(MockDelay.duration, Duration.zero);
    expect(MockDelay.standard, const Duration(milliseconds: 400));
  });

  group('success fixtures', () {
    test('a repository returns data in one line', () async {
      expect(await MockHomeRepository(fixtures).bannerCount(), 5);
    });

    test('data is parsed from the envelope', () async {
      final user = await fixtures.data(
        'auth_me.json',
        (d) => d['user'] as Map<String, dynamic>,
      );
      expect(user['phone'], '+962791234567');
    });

    test('variants', () async {
      final reason = await fixtures.data(
        'checkout_options_unavailable.json',
        (d) => ((d['methods'] as List).single as Map)['unavailable_reason'],
        variant: 'cliq_disabled',
      );
      expect(reason, 'cliq_disabled');

      final coupon = await fixtures.data(
        'checkout_options_coupon.json',
        (d) => d['coupon'],
        variant: 'applied',
      );
      expect(coupon, {'code': 'SAVE10'});
    });

    test('an unknown variant is an ArgumentError', () {
      expect(
        fixtures.data(
          'checkout_options_coupon.json',
          (d) => d,
          variant: 'nope',
        ),
        throwsArgumentError,
      );
    });

    test('each load is a fresh copy', () async {
      final first = await fixtures.load('home.json');
      first['data'] = null;
      final second = await fixtures.load('home.json');
      expect(second['data'], isNotNull);
    });
  });

  group('error fixtures', () {
    test('a repository throws an ApiException in one line', () async {
      await expectLater(
        MockHomeRepository(fixtures).failing(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.errorCode, 'errorCode', 'maintenance')
              .having((e) => e.message, 'message', isNotEmpty),
        ),
      );
    });

    test('status, errors and data come from the fixture', () async {
      final validation = await fixtures.apiException('validation_failed');
      expect(validation.statusCode, 422);
      expect(validation.fieldError('phone'), isNotNull);

      final cooldown = await fixtures.apiException('otp_cooldown');
      expect(cooldown.statusCode, 429);
      expect(cooldown.dataInt('resend_cooldown'), 42);

      final suspended = await fixtures.apiException('account_suspended');
      expect(suspended.statusCode, 403);
    });
  });

  group('delay', () {
    tearDown(() => MockDelay.duration = Duration.zero);

    test('success and error calls wait the configured delay', () async {
      MockDelay.duration = const Duration(milliseconds: 60);

      final watch = Stopwatch()..start();
      await fixtures.data('empty_ok.json', (d) => d);
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(55));

      watch.reset();
      await expectLater(
        fixtures.fail('not_found'),
        throwsA(isA<ApiException>()),
      );
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(55));
    });
  });
}
