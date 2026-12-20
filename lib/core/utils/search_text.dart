// Text folding for on-device search (covered countries, Help's FAQ, the
// device check). The same rules as the website's search,
// `App\Support\ArabicText::normalize` (API.md §2.5, `search_terms`).

/// [text] folded for searching: lower case; no Arabic diacritics or
/// tatweel; one form each for alef (أ إ آ ٱ → ا), yaa (ى ی ئ → ي), waw
/// (ؤ → و), taa marbuta (ة → ه) and kaf (ک → ك); Arabic-Indic digits as
/// 0–9; and runs of spaces as one space.
String foldSearchText(String text) {
  final out = StringBuffer();
  var space = false;
  for (final rune in text.toLowerCase().trim().runes) {
    // Harakat, superscript alef and tatweel.
    if ((rune >= 0x064B && rune <= 0x065F) || rune == 0x0670) continue;
    if (rune == 0x0640) continue;
    if (rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0xA0) {
      space = true;
      continue;
    }
    if (space) {
      out.write(' ');
      space = false;
    }
    out.writeCharCode(switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
      0x0649 || 0x06CC || 0x0626 => 0x064A,
      0x0624 => 0x0648,
      0x0629 => 0x0647,
      0x06A9 => 0x0643,
      >= 0x0660 && <= 0x0669 => 0x30 + rune - 0x0660,
      >= 0x06F0 && <= 0x06F9 => 0x30 + rune - 0x06F0,
      _ => rune,
    });
  }
  return out.toString();
}
