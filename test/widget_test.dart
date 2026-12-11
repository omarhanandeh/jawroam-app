import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/main.dart';

void main() {
  testWidgets('App starts and shows Arabic title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: JawroamApp()));
    await tester.pumpAndSettle();
    expect(find.text('جوروم'), findsWidgets);
  });
}
