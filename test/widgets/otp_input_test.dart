// T-R.2: OtpInput as the verify page uses it, one keystroke at a time.
//
// Layout, paste and the error state are in test/core/widgets/
// otp_resend_test.dart; these tests type the way a person does: one
// editing update per key, through the text input connection.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/widgets/otp_input.dart';

import '../helpers/widget_test_app.dart';

Finder get _field => find.byKey(const ValueKey('otpField'));
Finder _box(int i) => find.byKey(ValueKey('otpBox$i'));

String _boxes(WidgetTester tester) => [
  for (var i = 0; i < OtpInput.defaultLength; i++)
    tester
        .widget<Text>(find.descendant(of: _box(i), matching: find.byType(Text)))
        .data!,
].join();

TextEditingValue _value(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).textEditingValue;

/// Types [keys] one at a time after what is in the field.
Future<void> _type(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    final text = _value(tester).text + key;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    await tester.pump();
  }
}

/// One backspace at the end of the field.
Future<void> _backspace(WidgetTester tester) async {
  final now = _value(tester).text;
  final text = now.substring(0, now.length - 1);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
  await tester.pump();
}

/// The input on a page like 10.1.2: the parent owns the controller, clears
/// it after a wrong code, and can turn the input off while verifying.
class _Host extends StatefulWidget {
  const _Host({required this.onCompleted});

  final ValueChanged<String> onCompleted;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final controller = TextEditingController();
  bool enabled = true;
  String? error;

  void wrongCode(String message) => setState(() {
    controller.clear();
    error = message;
  });

  void disable() => setState(() => enabled = false);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: OtpInput(
      controller: controller,
      enabled: enabled,
      errorText: error,
      autofocus: true,
      onChanged: (_) {
        if (error != null) setState(() => error = null);
      },
      onCompleted: widget.onCompleted,
    ),
  );
}

void main() {
  testWidgets('typing key by key fills the boxes and completes once', (
    tester,
  ) async {
    final done = <String>[];
    final changes = <String>[];
    await pumpWidgetInApp(
      tester,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: OtpInput(onChanged: changes.add, onCompleted: done.add),
      ),
    );
    await tester.tap(_box(0));
    await tester.pump();

    await _type(tester, '48291');
    expect(_boxes(tester), '48291');
    expect(done, isEmpty);
    await _type(tester, '3');
    expect(_boxes(tester), '482913');
    expect(done, ['482913']);
    expect(changes, ['4', '48', '482', '4829', '48291', '482913']);
  });

  testWidgets('letters and symbols typed between digits are dropped', (
    tester,
  ) async {
    await pumpWidgetInApp(
      tester,
      child: const Padding(padding: EdgeInsets.all(24), child: OtpInput()),
    );
    await tester.tap(_box(0));
    await tester.pump();
    await _type(tester, '4a8-2 ');
    expect(_boxes(tester), '482');
  });

  testWidgets('Arabic-Indic digits typed one by one become Western', (
    tester,
  ) async {
    final done = <String>[];
    await pumpWidgetInApp(
      tester,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: OtpInput(onCompleted: done.add),
      ),
    );
    await tester.tap(_box(0));
    await tester.pump();
    await _type(tester, '٤٨٢٩١٣');
    expect(_boxes(tester), '482913');
    expect(done, ['482913']);
  });

  testWidgets('backspace then a new digit fixes the last box', (tester) async {
    final done = <String>[];
    await pumpWidgetInApp(
      tester,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: OtpInput(onCompleted: done.add),
      ),
    );
    await tester.tap(_box(0));
    await tester.pump();
    await _type(tester, '482913');
    await _backspace(tester);
    expect(_boxes(tester), '48291');
    await _type(tester, '0');
    expect(_boxes(tester), '482910');
    expect(done, ['482913', '482910']);
  });

  testWidgets('a wrong code: the page clears it, typing again completes', (
    tester,
  ) async {
    final done = <String>[];
    await pumpWidgetInApp(tester, child: _Host(onCompleted: done.add));
    final host = tester.state<_HostState>(find.byType(_Host));

    await _type(tester, '000000');
    expect(done, ['000000']);

    // As 10.1.2 does on otp_invalid: clear the boxes, show the error.
    host.wrongCode('الرمز غلط');
    await tester.pump();
    expect(_boxes(tester), '');
    expect(find.text('الرمز غلط'), findsOneWidget);

    await _type(tester, '4');
    expect(find.text('الرمز غلط'), findsNothing, reason: 'typing clears it');
    await _type(tester, '82913');
    expect(done, ['000000', '482913']);
  });

  testWidgets('disabled while verifying: keys do nothing', (tester) async {
    await pumpWidgetInApp(tester, child: _Host(onCompleted: (_) {}));
    final host = tester.state<_HostState>(find.byType(_Host));
    await _type(tester, '48');
    host.disable();
    await tester.pump();

    expect(tester.widget<TextField>(_field).enabled, isFalse);
    await tester.tap(_box(4), warnIfMissed: false);
    await tester.pump();
    expect(_boxes(tester), '48');
  });
}
