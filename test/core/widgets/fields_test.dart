import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/network/api_exception.dart';
import 'package:jawroam_app/core/theme/app_colors.dart';
import 'package:jawroam_app/core/widgets/app_text_field.dart';
import 'package:jawroam_app/core/widgets/search_field.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../helpers/widget_test_app.dart';

/// A 422 `validation_failed` like API.md §1.2.
ApiException validationError() => ApiException.fromResponse(
  statusCode: 422,
  body: {
    'status': false,
    'message': 'The given data was invalid.',
    'error_code': 'validation_failed',
    'errors': {
      'email': ['البريد الإلكتروني مستخدم.', 'second message'],
      'phone': ['رقم الهاتف غير صحيح.'],
    },
  },
);

InputDecoration _decoration(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).decoration!;

Widget _wrap(Widget child) =>
    Padding(padding: const EdgeInsets.all(16), child: child);

void main() {
  group('AppTextField', () {
    testWidgets('label above a 48px box, radius 12, bordered by default', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const AppTextField(label: 'الاسم الكامل', hint: 'مثلاً')),
      );
      expect(
        tester.getBottomLeft(find.text('الاسم الكامل')).dy,
        lessThan(tester.getTopLeft(find.byType(TextField)).dy),
      );
      expect(tester.getSize(find.byType(TextField)).height, 48);
      final d = _decoration(tester);
      expect(d.fillColor, AppPalette.surface);
      final idle = d.enabledBorder! as OutlineInputBorder;
      expect(idle.borderRadius, const BorderRadius.all(Radius.circular(12)));
      expect(idle.borderSide.color, AppPalette.border);
      final focus = d.focusedBorder! as OutlineInputBorder;
      expect(focus.borderSide.color, AppPalette.accent);
      expect(focus.borderSide.width, 2);
      final label = tester.widget<Text>(find.text('الاسم الكامل'));
      expect(label.style?.fontSize, 14);
      expect(label.style?.fontWeight, FontWeight.w600);
    });

    testWidgets('filled variant uses surfaceLow', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const AppTextField(variant: AppTextFieldVariant.filled)),
      );
      expect(_decoration(tester).fillColor, AppPalette.surfaceLow);
    });

    testWidgets('shows the first 422 message for its field', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          AppTextField(
            label: 'البريد الإلكتروني',
            helperText: 'helper',
            apiError: validationError(),
            apiField: 'email',
          ),
        ),
      );
      expect(find.text('البريد الإلكتروني مستخدم.'), findsOneWidget);
      expect(find.text('second message'), findsNothing);
      // The error replaces the helper and turns the border red.
      expect(find.text('helper'), findsNothing);
      final idle = _decoration(tester).enabledBorder! as OutlineInputBorder;
      expect(idle.borderSide.color, AppPalette.error);
      expect(find.byIcon(Symbols.error), findsOneWidget);
    });

    testWidgets('a field with no entry in the map shows no error', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          AppTextField(
            helperText: 'helper',
            apiError: validationError(),
            apiField: 'name',
          ),
        ),
      );
      expect(find.byIcon(Symbols.error), findsNothing);
      expect(find.text('helper'), findsOneWidget);
      final idle = _decoration(tester).enabledBorder! as OutlineInputBorder;
      expect(idle.borderSide.color, AppPalette.border);
    });

    test('errorText wins over the API error', () {
      expect(
        AppTextField.resolveError(
          errorText: 'local',
          apiError: validationError(),
          apiField: 'phone',
        ),
        'local',
      );
      expect(
        AppTextField.resolveError(
          apiError: validationError(),
          apiField: 'phone',
        ),
        'رقم الهاتف غير صحيح.',
      );
      expect(AppTextField.resolveError(apiField: 'phone'), isNull);
    });

    testWidgets('obscure toggle shows and hides the password', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(const AppTextField(label: 'كلمة السر', obscure: true)),
      );
      bool obscured() =>
          tester.widget<TextField>(find.byType(TextField)).obscureText;

      expect(obscured(), isTrue);
      expect(find.byTooltip('إظهار كلمة السر'), findsOneWidget);
      expect(find.byIcon(Symbols.visibility_off), findsOneWidget);

      await tester.tap(find.byTooltip('إظهار كلمة السر'));
      await tester.pump();
      expect(obscured(), isFalse);
      expect(find.byTooltip('إخفاء كلمة السر'), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(Symbols.visibility));
      expect(icon.color, AppPalette.secondary);
    });

    testWidgets('LTR fields stay LTR in Arabic', (tester) async {
      final controller = TextEditingController(text: 'name@example.com');
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          AppTextField(
            label: 'البريد الإلكتروني',
            controller: controller,
            hint: 'name@example.com',
            ltr: true,
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textDirection, TextDirection.ltr);
      expect(field.textAlign, TextAlign.left);
      expect(field.decoration!.hintTextDirection, TextDirection.ltr);
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.textDirection, TextDirection.ltr);
      // The label still follows the app (RTL: right-aligned).
      final box = tester.getRect(find.byType(AppTextField));
      expect(
        tester.getTopRight(find.text('البريد الإلكتروني')).dx,
        closeTo(box.right, 1),
      );
    });

    testWidgets('a plain field follows the app direction', (tester) async {
      await pumpWidgetInApp(tester, child: _wrap(const AppTextField()));
      // No override: it inherits the app's RTL.
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.textDirection, isNull);
      expect(
        Directionality.of(tester.element(find.byType(EditableText))),
        TextDirection.rtl,
      );
    });

    testWidgets('leading icon and label trailing widget', (tester) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          AppTextField(
            label: 'كلمة السر الحالية',
            leadingIcon: Symbols.person,
            labelTrailing: TextButton(
              onPressed: () {},
              child: const Text('نسيت كلمة السر؟'),
            ),
          ),
        ),
      );
      expect(find.byIcon(Symbols.person), findsOneWidget);
      // RTL: the trailing link sits left of the label.
      expect(
        tester.getCenter(find.text('نسيت كلمة السر؟')).dx,
        lessThan(tester.getCenter(find.text('كلمة السر الحالية')).dx),
      );
    });
  });

  group('SearchField', () {
    testWidgets('debounces onChanged until typing pauses', (tester) async {
      final queries = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(SearchField(onChanged: queries.add, hint: 'ابحث')),
      );

      await tester.enterText(find.byType(TextField), 'tu');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(find.byType(TextField), 'tur');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(find.byType(TextField), 'turkey ');
      await tester.pump(const Duration(milliseconds: 299));
      expect(queries, isEmpty);

      await tester.pump(const Duration(milliseconds: 1));
      expect(queries, ['turkey']);

      // The same query again doesn't report twice.
      await tester.enterText(find.byType(TextField), 'turkey');
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['turkey']);
    });

    testWidgets('the clear button appears with text and reports at once', (
      tester,
    ) async {
      final queries = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(SearchField(onChanged: queries.add)),
      );
      expect(find.byTooltip('مسح البحث'), findsNothing);

      await tester.enterText(find.byType(TextField), 'uae');
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['uae']);
      expect(find.byTooltip('مسح البحث'), findsOneWidget);

      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pump();
      expect(queries, ['uae', '']);
      expect(find.text('uae'), findsNothing);
      expect(find.byTooltip('مسح البحث'), findsNothing);

      // No late report from the cancelled timer.
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['uae', '']);
    });

    testWidgets('cleared from outside, the same query is reported again', (
      tester,
    ) async {
      final queries = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          SearchField(onChanged: queries.add, controller: controller),
        ),
      );
      await tester.enterText(find.byType(TextField), 'iphone');
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['iphone']);

      // The owner clears its controller: reported at once, like the button.
      controller.clear();
      await tester.pump();
      expect(queries, ['iphone', '']);

      await tester.enterText(find.byType(TextField), 'iphone');
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['iphone', '', 'iphone']);
    });

    testWidgets('maxLength stops typing and pasting there', (tester) async {
      final queries = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(SearchField(onChanged: queries.add, maxLength: 5)),
      );
      await tester.enterText(find.byType(TextField), 'istanbul');
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['istan']);
      expect(find.text('istan'), findsOneWidget);
    });

    testWidgets('submit reports without waiting', (tester) async {
      final queries = <String>[];
      final submitted = <String>[];
      await pumpWidgetInApp(
        tester,
        child: _wrap(
          SearchField(onChanged: queries.add, onSubmitted: submitted.add),
        ),
      );
      await tester.enterText(find.byType(TextField), 'europe');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(queries, ['europe']);
      expect(submitted, ['europe']);
      await tester.pump(SearchField.defaultDebounce);
      expect(queries, ['europe']);
    });

    testWidgets('48px by default, 56px for the Store; icon on the start', (
      tester,
    ) async {
      await pumpWidgetInApp(
        tester,
        child: _wrap(SearchField(onChanged: (_) {})),
      );
      final box = tester.getRect(find.byType(SearchField));
      expect(box.height, 48);
      // RTL: the search icon is on the right.
      expect(
        tester.getCenter(find.byIcon(Symbols.search)).dx,
        greaterThan(box.center.dx),
      );

      await pumpWidgetInApp(
        tester,
        child: _wrap(SearchField(onChanged: (_) {}, height: 56)),
      );
      expect(tester.getSize(find.byType(SearchField)).height, 56);
    });
  });
}
