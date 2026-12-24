// T-R.4: what a screen reader reads, in order, on the main screens in
// Arabic (RTL). Uses Flutter's simulated traversal, which follows the
// same reading order as TalkBack and VoiceOver: right to left, top to
// bottom, with sort keys where a screen sets them.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../flows/flow_helpers.dart';
import 'accessibility_test.dart' show openScreen;
import '../helpers/titles.dart';

/// The labels read on [location], in traversal order (empty ones left out).
Future<List<String>> readOut(
  WidgetTester tester,
  String location, {
  bool signedIn = false,
  String lang = 'ar',
}) async {
  final app = await openScreen(
    tester,
    location,
    lang: lang,
    scale: 1,
    signedIn: signedIn,
  );
  final labels = [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.label.trim().isNotEmpty) node.label.replaceAll('\n', ' '),
  ];
  await goTo(app, '/esims');
  await goTo(app, '/account');
  await leave(app);
  return labels;
}

/// Checks that [labels] has an entry starting with each of [expected], in
/// that order (other labels may come between).
void expectInOrder(List<String> labels, List<String> expected) {
  var from = 0;
  for (final text in expected) {
    final at = labels.indexWhere((l) => l.startsWith(text), from);
    expect(at, isNot(-1), reason: '"$text" after ${expected.first} in $labels');
    from = at + 1;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void a11yTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        final semantics = tester.ensureSemantics();
        await body(tester);
        semantics.dispose();
      });

  a11yTest('Store: header from the right, tabs, rows, then the tab bar', (
    tester,
  ) async {
    final labels = await readOut(tester, '/store');
    expectInOrder(labels, [
      'جوروم', // start (right) of the header
      'تسجيل الدخول', // end (left)
      'وين بدك شريحة eSIM؟',
      'دول', // tabs, right to left
      'مناطق',
      'عالمية',
      'تركيا',
      'المتجر', // tab bar, right to left
      'شرائحي',
      'حسابي',
    ]);
    // Only the slide in view is read; the peeking one isn't.
    expect(labels.where((l) => l.contains('من 5')), hasLength(1));
  });

  a11yTest('Login: title, then the fields, then the actions', (tester) async {
    final labels = await readOut(tester, '/auth/login');
    expectInOrder(labels, [
      'أهلاً فيك من جديد',
      // The phone field is announced with its label and +962, before the
      // number; the +962 block isn't read on its own after it.
      'رقم الهاتف، الأردن +962',
      'كلمة السر',
      'نسيت كلمة السر؟',
      'تسجيل الدخول',
      'أنشئ حساب جديد',
    ]);
    expect(labels.where((l) => l == 'الأردن +962'), isEmpty);
    expect(labels.where((l) => l == 'رقم الهاتف'), isEmpty);
  });

  a11yTest('شرائحي: each card is read before its own action', (tester) async {
    final labels = await readOut(tester, '/esims', signedIn: true);
    expectInOrder(labels, [
      'طلباتي',
      isolatedTitle('تركيا • 3 GB • 15 يوم'), // 1201
      'كمّل الدفع', // its action
      isolatedTitle('تركيا • 1 GB • 7 أيام'), // 1202, no action
      isolatedTitle('تركيا • 3 GB • 15 يوم'), // 1203
      'تفاصيل الشريحة',
    ]);
    final first = labels.indexWhere((l) => l.contains('JW-20261214-0050'));
    expect(labels[first + 1], 'كمّل الدفع');
  });

  a11yTest('Checkout: package, phone, payment, total, then Pay now', (
    tester,
  ) async {
    final labels = await readOut(
      tester,
      '/checkout?package_id=302&days=15&slug=turkey',
      signedIn: true,
    );
    expectInOrder(labels, [
      'الدفع',
      isolatedTitle('تركيا • 3 GB • 15 يوم'),
      'طريقة الدفع',
      'CliQ',
      'عندك كود خصم؟',
      'الإجمالي',
      'ادفع الآن',
    ]);
  });

  a11yTest('Edit account: the verified phone reads as one field', (
    tester,
  ) async {
    final labels = await readOut(tester, '/account/edit', signedIn: true);
    expectInOrder(labels, [
      'تعديل الحساب',
      'الاسم الكامل',
      'البريد الإلكتروني',
      'رقم الهاتف، موثّق، الأردن +962',
      'حفظ التغييرات',
    ]);
    expect(labels.where((l) => l == 'موثّق'), isEmpty);
  });

  a11yTest('English reads left to right: brand, then Log in', (tester) async {
    final labels = await readOut(tester, '/store', lang: 'en');
    expectInOrder(labels, ['Jawroam', 'Log in', 'Countries', 'Regions']);
    expectInOrder(labels, ['Store', 'My eSIMs', 'Account']);
  });
}
