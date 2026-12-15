import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jawroam_app/core/utils/bidi.dart';

void main() {
  test('autoIsolate wraps the value in FSI…PDI', () {
    expect(autoIsolate('Turkey'), '\u2068Turkey\u2069');
    expect(stripBidiMarks(autoIsolate('تركيا')), 'تركيا');
  });

  test('ltrIsolate wraps the value in LRI…PDI', () {
    expect(ltrIsolate('+962791234567'), '\u2066+962791234567\u2069');
  });

  test('stripBidiMarks removes marks, embeddings and isolates', () {
    expect(stripBidiMarks(ltrIsolate('JR94821')), 'JR94821');
    expect(stripBidiMarks('\u200E5 GB\u200F'), '5 GB');
    expect(stripBidiMarks('\u202A#JR-94821\u202C'), '#JR-94821');
    expect(stripBidiMarks('\u061C9.50 د.أ'), '9.50 د.أ');
    expect(stripBidiMarks('متبقي 2.9 GB'), 'متبقي 2.9 GB');
  });

  testWidgets('Ltr lays out its child left-to-right inside RTL', (
    tester,
  ) async {
    late TextDirection inner;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Ltr(
          child: Builder(
            builder: (context) {
              inner = Directionality.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(inner, TextDirection.ltr);
  });
}
