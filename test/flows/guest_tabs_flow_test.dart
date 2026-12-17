// T-R.2 flow: a guest on شرائحي or حسابي sees the in-tab login prompt (no
// redirect), logs in, and lands back on the same tab, signed in.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/session/session_provider.dart';
import 'package:jawroam_app/core/widgets/guest_login_prompt.dart';
import 'package:jawroam_app/features/account/presentation/profile_page.dart';
import 'package:jawroam_app/features/auth/presentation/login_page.dart';
import 'package:jawroam_app/features/esims/presentation/esims_page.dart';
import 'package:jawroam_app/core/widgets/order_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';
import 'flow_helpers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const tabs = [
    (label: 'شرائحي', path: '/esims', page: EsimsPage),
    (label: 'حسابي', path: '/account', page: ProfilePage),
  ];

  for (final tab in tabs) {
    testWidgets('${tab.label}: prompt → login → back on ${tab.label}', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final app = await pumpTestApp(tester);
      expect(app.location, '/store');

      await tapAndSettle(tester, find.text(tab.label));
      expect(app.location, tab.path, reason: 'no redirect for a guest');
      expect(find.byType(tab.page), findsOneWidget);
      expect(find.byType(GuestLoginPrompt), findsOneWidget);

      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(GuestLoginPrompt),
          matching: button('تسجيل الدخول'),
        ),
      );
      expect(find.byType(LoginPage), findsOneWidget);
      expect(top(app), '/auth/login?from=${Uri.encodeComponent(tab.path)}');

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '0791234567');
      await tester.enterText(fields.at(1), 'secret123');
      await tester.pump();
      await tapAndSettle(tester, button('تسجيل الدخول'));

      expect(app.container.read(sessionProvider).isSignedIn, isTrue);
      expect(app.location, tab.path);
      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(tab.page), findsOneWidget);
      expect(find.byType(GuestLoginPrompt), findsNothing);
      if (tab.page == EsimsPage) {
        expect(find.byType(OrderCard), findsWidgets, reason: 'the orders load');
      } else {
        expect(find.text('Omar Ali'), findsWidgets);
      }

      // The other signed-in tab opens without a prompt too.
      final other = tabs.firstWhere((t) => t != tab);
      await tapAndSettle(tester, find.text(other.label));
      expect(app.location, other.path);
      expect(find.byType(GuestLoginPrompt), findsNothing);
    });
  }
}
