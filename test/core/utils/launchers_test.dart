import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/launchers.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  late List<(Uri, LaunchMode)> launched;

  Future<bool> succeeds(Uri uri, LaunchMode mode) async {
    launched.add((uri, mode));
    return true;
  }

  setUp(() => launched = []);

  group('openUrl', () {
    test('opens a valid URL outside the app', () async {
      expect(
        await openUrl('https://jawroam.com/ar/terms', launcher: succeeds),
        isTrue,
      );
      expect(launched.single.$1.toString(), 'https://jawroam.com/ar/terms');
      expect(launched.single.$2, LaunchMode.externalApplication);
    });

    test(
      'returns false for a missing or invalid URL without launching',
      () async {
        for (final url in [null, '', '   ', 'not a url', 'https://', '/path']) {
          expect(await openUrl(url, launcher: succeeds), isFalse, reason: url);
        }
        expect(launched, isEmpty);
      },
    );

    test('returns false when it cannot be opened', () async {
      expect(
        await openUrl('https://jawroam.com', launcher: (_, _) async => false),
        isFalse,
      );
      expect(
        await openUrl(
          'https://jawroam.com',
          launcher: (_, _) async =>
              throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
        ),
        isFalse,
      );
    });
  });

  group('openExternalLink', () {
    test('opens web pages, WhatsApp, calls and emails', () async {
      const urls = [
        'https://jawroam.com/ar/offers',
        'http://example.com/page',
        'https://wa.me/962790000000',
        'whatsapp://send?phone=962790000000',
        'tel:+962790000000',
        'mailto:help@jawroam.com',
        'HTTPS://JAWROAM.COM/x',
      ];
      for (final url in urls) {
        expect(
          await openExternalLink(url, launcher: succeeds),
          isTrue,
          reason: url,
        );
      }
      expect(launched, hasLength(urls.length));
      expect(launched.map((l) => l.$2).toSet(), {
        LaunchMode.externalApplication,
      });
    });

    test('refuses every other scheme, and a missing or relative URL', () async {
      for (final url in [
        'intent://scan/#Intent;scheme=zxing;package=com.evil;end',
        'sms:+962790000000?body=hi',
        'file:///etc/hosts',
        'javascript:alert(1)',
        'market://details?id=com.evil',
        'evilapp://open',
        'content://com.android.contacts/contacts/1',
        '/ar/offers',
        '',
        null,
      ]) {
        expect(
          await openExternalLink(url, launcher: succeeds),
          isFalse,
          reason: '$url',
        );
      }
      expect(launched, isEmpty);
    });
  });

  group('openWhatsApp', () {
    test('prefills the message', () async {
      expect(
        await openWhatsApp(
          'https://wa.me/962790000000',
          message: 'Order #JR-1042 • تركيا',
          launcher: succeeds,
        ),
        isTrue,
      );
      final uri = launched.single.$1;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/962790000000');
      expect(uri.queryParameters['text'], 'Order #JR-1042 • تركيا');
      expect(launched.single.$2, LaunchMode.externalApplication);
    });

    test('spaces are %20, never +, and a real + survives', () {
      final uri = whatsappUri(
        'https://wa.me/962790000000',
        message: 'Order #JR-1042 • تركيا 3+1 GB',
      )!;
      expect(uri.query, startsWith('text=Order%20%23JR-1042%20'));
      expect(uri.query, isNot(contains('+')));
      expect(uri.query, contains('3%2B1%20GB'));
      expect(uri.queryParameters['text'], 'Order #JR-1042 • تركيا 3+1 GB');
    });

    test('keeps the parameters the URL already has', () {
      final uri = whatsappUri(
        'https://api.whatsapp.com/send?phone=962790000000',
        message: 'hi there',
      )!;
      expect(uri.query, 'phone=962790000000&text=hi%20there');
    });

    test('no text parameter without a message', () {
      expect(
        whatsappUri('https://wa.me/962790000000', message: '  ').toString(),
        'https://wa.me/962790000000',
      );
      expect(
        whatsappUri('https://wa.me/962790000000').toString(),
        'https://wa.me/962790000000',
      );
    });

    test('returns false for a missing URL', () async {
      expect(
        await openWhatsApp(null, message: 'hi', launcher: succeeds),
        isFalse,
      );
      expect(await openWhatsApp('', launcher: succeeds), isFalse);
      expect(launched, isEmpty);
    });

    test('returns false when WhatsApp cannot be opened', () async {
      expect(
        await openWhatsApp(
          'https://wa.me/962790000000',
          launcher: (_, _) async => throw PlatformException(code: 'x'),
        ),
        isFalse,
      );
    });
  });
}
