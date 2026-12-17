// Text folding for on-device search (covered countries, Help's FAQ).

/// [text] folded for searching: lower case, no Arabic diacritics or
/// tatweel, and one form each for alef (أ إ آ ٱ → ا), yaa (ى → ي) and taa
/// marbuta (ة → ه).
String foldSearchText(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().trim().runes) {
    // Harakat, superscript alef and tatweel.
    if ((rune >= 0x064B && rune <= 0x065F) || rune == 0x0670) continue;
    if (rune == 0x0640) continue;
    out.writeCharCode(switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
      0x0649 => 0x064A,
      0x0629 => 0x0647,
      _ => rune,
    });
  }
  return out.toString();
}
