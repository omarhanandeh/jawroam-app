import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/app/deep_links.dart';
import 'package:jawroam_app/app/router.dart';
import 'package:jawroam_app/core/config/app_config_provider.dart';
import 'package:jawroam_app/core/session/session_provider.dart';

void main() {
  String? map(String url) => webLinkLocation(Uri.parse(url));

  group('webLinkLocation', () {
    test('destination pages go through the resolver, with the package', () {
      expect(
        map('https://jawroam.com/en/esim/turkey'),
        '/link/destination/turkey',
      );
      expect(
        map('https://jawroam.com/ar/esim/turkey?package=303&days=7'),
        '/link/destination/turkey?package_id=303',
      );
      expect(
        map('https://www.jawroam.com/en/esim/europe/'),
        '/link/destination/europe',
      );
      // No locale: the website redirects it the same way.
      expect(
        map('https://jawroam.com/esim/turkey'),
        '/link/destination/turkey',
      );
    });

    test('a package that is not a number is dropped', () {
      expect(
        map('https://jawroam.com/en/esim/turkey?package=abc'),
        '/link/destination/turkey',
      );
    });

    test('Arabic slugs stay encoded for the resolver', () {
      expect(
        map('https://jawroam.com/ar/esim/%D8%AA%D8%B1%D9%83%D9%8A%D8%A7'),
        '/link/destination/%D8%AA%D8%B1%D9%83%D9%8A%D8%A7',
      );
    });

    test('countries/* is the same as esim/*, countries/search is 01.1', () {
      expect(
        map('https://jawroam.com/en/countries/turkey?package=5'),
        '/link/destination/turkey?package_id=5',
      );
      expect(
        map('https://jawroam.com/ar/countries/search?q=tr'),
        AppRoutes.storeDestinations,
      );
    });

    test('orders go to the eSIMs tab', () {
      expect(map('https://jawroam.com/ar/account/orders'), '/esims');
      expect(map('https://jawroam.com/en/account/orders/1203'), '/esims/1203');
      expect(map('https://jawroam.com/en/account/orders/abc'), isNull);
      expect(map('https://jawroam.com/en/account/orders/0'), isNull);
    });

    test('a CliQ checkout goes to order received (06)', () {
      expect(
        map('https://jawroam.com/ar/checkout/cliq/1203'),
        '/checkout/pending/1203',
      );
      expect(map('https://jawroam.com/ar/checkout/cliq/x'), isNull);
    });

    test('paths without a screen, other hosts and other schemes', () {
      expect(map('https://jawroam.com/ar/how-it-works'), isNull);
      expect(map('https://jawroam.com/ar'), isNull);
      expect(map('https://jawroam.com/'), isNull);
      expect(map('https://jawroam.com/fr/esim/turkey'), isNull);
      expect(map('https://jawroam.com/en/checkout/pay/12'), isNull);
      expect(map('https://evil.example/en/esim/turkey'), isNull);
      expect(map('https://jawroam.com.evil.example/en/esim/turkey'), isNull);
      expect(map('ftp://jawroam.com/en/esim/turkey'), isNull);
    });

    test('the path and query alone map the same as the URL', () {
      expect(
        map('/en/esim/turkey?package=303'),
        '/link/destination/turkey?package_id=303',
      );
      expect(map('/ar/account/orders/7'), '/esims/7');
    });

    test('the host is case-insensitive', () {
      expect(
        map('https://JawRoam.com/en/esim/turkey'),
        '/link/destination/turkey',
      );
    });
  });

  group('webLinkRedirect', () {
    String? redirect(String url) => webLinkRedirect(Uri.parse(url));

    test('website links without a screen go to the Store', () {
      expect(redirect('https://jawroam.com/ar/how-it-works'), '/store');
      expect(redirect('/en/about'), '/store');
      expect(redirect('/ar'), '/store');
      expect(redirect('/en/account/orders/abc'), '/store');
    });

    test('app routes are not website links', () {
      for (final location in [
        '/store',
        '/store/country/turkey',
        '/esims/5',
        '/account/orders',
        '/checkout/pending/3',
        '/auth/login?from=/esims',
        '/link/destination/turkey',
        '/splash',
      ]) {
        expect(redirect(location), isNull, reason: location);
      }
    });
  });

  group('appRedirect', () {
    String? redirect(String location, SessionState session) => appRedirect(
      uri: Uri.parse(location),
      session: session,
      features: const FeatureFlags(),
      updateRequired: false,
    );

    test('maps a website link first, before every other guard', () {
      expect(
        redirect('/en/account/orders/5', const SessionUnknown()),
        '/esims/5',
      );
      expect(
        redirect(
          'https://jawroam.com/en/esim/turkey?package=3',
          const SessionGuest(),
        ),
        '/link/destination/turkey?package_id=3',
      );
    });

    test('then a guest signs in first for an order', () {
      expect(
        redirect('/esims/5', const SessionGuest()),
        AppRoutes.loginLocation(from: '/esims/5'),
      );
      expect(
        redirect('/checkout/pending/5', const SessionGuest()),
        AppRoutes.loginLocation(from: '/checkout/pending/5'),
      );
    });

    test('the destination resolver is public', () {
      expect(
        redirect('/link/destination/turkey', const SessionGuest()),
        isNull,
      );
    });
  });
}
