import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/config/release_guard.dart';

void main() {
  testWidgets('shows the reason, without the app around it', (tester) async {
    await tester.pumpWidget(
      const ReleaseConfigErrorApp(message: 'no API_BASE_URL here'),
    );
    expect(find.text('This build is not configured'), findsOneWidget);
    expect(find.text('no API_BASE_URL here'), findsOneWidget);
  });
}
