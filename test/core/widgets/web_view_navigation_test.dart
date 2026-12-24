import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/app_web_view_page.dart';

final _devices = Uri.parse('https://jawroam.com/ar/devices?embed=1');
final _terms = Uri.parse('https://jawroam.com/en/terms?embed=1');

WebViewNavigation _nav(String url, {Uri? page, bool isMainFrame = true}) =>
    webViewNavigation(
      Uri.tryParse(url),
      page: page ?? _devices,
      isMainFrame: isMainFrame,
    );

void main() {
  group('inside the web view', () {
    test('the page it opened', () {
      expect(_nav(_devices.toString()), WebViewNavigation.inside);
      expect(_nav(_terms.toString(), page: _terms), WebViewNavigation.inside);
    });

    test('anchors on the same page', () {
      expect(
        _nav('https://jawroam.com/en/terms?embed=1#refunds', page: _terms),
        WebViewNavigation.inside,
      );
      expect(
        _nav(
          'https://jawroam.com/en/terms?embed=1#top',
          page: Uri.parse('https://jawroam.com/en/terms?embed=1#refunds'),
        ),
        WebViewNavigation.inside,
      );
    });

    test('a device page opened from the embedded list keeps embed=1', () {
      expect(
        _nav('https://jawroam.com/ar/devices/apple-iphone-15?embed=1'),
        WebViewNavigation.inside,
      );
      expect(
        _nav('https://www.jawroam.com/ar/devices/pixel-8?embed=1&ref=list'),
        WebViewNavigation.inside,
      );
    });

    test('frames inside the page', () {
      expect(
        _nav('https://www.youtube.com/embed/abc', isMainFrame: false),
        WebViewNavigation.inside,
      );
      expect(_nav('about:blank', isMainFrame: false), WebViewNavigation.inside);
    });
  });

  group('outside the app', () {
    test('a jawroam.com page without embed=1', () {
      expect(_nav('https://jawroam.com/ar'), WebViewNavigation.outside);
      expect(
        _nav('https://jawroam.com/ar/devices/apple-iphone-15'),
        WebViewNavigation.outside,
      );
      expect(
        _nav('https://jawroam.com/ar/devices?embed=0'),
        WebViewNavigation.outside,
      );
      // The same page without embed=1 is the full site.
      expect(
        _nav('https://jawroam.com/ar/devices#list'),
        WebViewNavigation.outside,
      );
    });

    test('other sites, even with embed=1', () {
      expect(_nav('https://www.apple.com/iphone'), WebViewNavigation.outside);
      expect(
        _nav('https://example.com/page?embed=1'),
        WebViewNavigation.outside,
      );
      expect(
        _nav('https://jawroam.com.evil.example/x?embed=1'),
        WebViewNavigation.outside,
      );
    });

    test('WhatsApp, mail and phone links', () {
      expect(_nav('https://wa.me/962790000000'), WebViewNavigation.outside);
      expect(
        _nav('whatsapp://send?phone=962790000000'),
        WebViewNavigation.outside,
      );
      expect(_nav('mailto:help@jawroam.com'), WebViewNavigation.outside);
      expect(_nav('tel:+962790000000'), WebViewNavigation.outside);
      // Also from a frame.
      expect(
        _nav('tel:+962790000000', isMainFrame: false),
        WebViewNavigation.outside,
      );
    });

    test('any other scheme is blocked', () {
      for (final url in [
        'intent://scan/#Intent;scheme=zxing;package=com.evil;end',
        'sms:+962790000000?body=hi',
        'file:///data/data/com.jawroam.app/shared_prefs/x.xml',
        'market://details?id=com.evil',
        'evilapp://open',
        'javascript:alert(1)',
      ]) {
        expect(_nav(url), WebViewNavigation.block, reason: url);
        expect(
          _nav(url, isMainFrame: false),
          WebViewNavigation.block,
          reason: url,
        );
      }
    });
  });

  group('blocked', () {
    test('nothing to open', () {
      expect(webViewNavigation(null, page: _devices), WebViewNavigation.block);
      expect(_nav('javascript:alert(1)'), WebViewNavigation.block);
      expect(_nav('about:blank'), WebViewNavigation.block);
      expect(_nav('https:///no-host'), WebViewNavigation.block);
    });
  });
}
