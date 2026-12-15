// Keeping numbers, phones, prices and codes left-to-right inside RTL text.
//
// Use [ltrIsolate] for a value inside a longer string, and [Ltr] for a whole
// widget. Strip the marks with [stripBidiMarks] before copying a value to the
// clipboard or sending it to the API.

import 'package:flutter/widgets.dart';

/// LEFT-TO-RIGHT ISOLATE (U+2066).
const String kLri = '\u2066';

/// FIRST STRONG ISOLATE (U+2068).
const String kFsi = '\u2068';

/// POP DIRECTIONAL ISOLATE (U+2069).
const String kPdi = '\u2069';

/// [value] wrapped in an LTR isolate, so it keeps its order inside RTL text,
/// for example a phone "+962 79 123 4567" or an order number "#JR-94821".
String ltrIsolate(String value) => '$kLri$value$kPdi';

/// [value] in an isolate that takes the direction of its first strong
/// letter: for text in the other script, such as an English country name in
/// an Arabic line ("Turkey • 42 دولة") or the reverse.
String autoIsolate(String value) => '$kFsi$value$kPdi';

final RegExp _bidiMarks = RegExp(
  '[\u200E\u200F\u061C\u202A-\u202E\u2066-\u2069]',
);

/// [value] without directional marks, embeddings or isolates (LRM, RLM, ALM,
/// LRE…RLO, PDF, LRI…PDI).
String stripBidiMarks(String value) => value.replaceAll(_bidiMarks, '');

/// Lays out [child] left-to-right whatever the app direction. Use it for a
/// widget showing only a number, phone, price or code, such as a `Text` with
/// a GB value or an OTP box row.
class Ltr extends StatelessWidget {
  const Ltr({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.ltr, child: child);
  }
}
