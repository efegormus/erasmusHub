/// Capitalizes the first letter of every word, so a name typed in lower case
/// ("mehmet eren adiyaman") is shown as "Mehmet Eren Adiyaman". The rest of
/// each word is left as typed. A word that starts with a lower case "i" gets
/// the Turkish capital "İ". Extra spaces are collapsed.
String capitalizeWords(String text) => text
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map(_capitalizeWord)
    .join(' ');

String _capitalizeWord(String word) {
  final first = String.fromCharCode(word.runes.first);
  final rest = String.fromCharCodes(word.runes.skip(1));
  final upper = first == 'i' ? 'İ' : first.toUpperCase();
  return '$upper$rest';
}

/// Writes a department name the same way however it was typed, so
/// "computer science", "Computer science" and "Computer Science" are one
/// department. Every word starts with a capital letter and the rest is lower
/// case. Turkish letters are replaced with English ones (İ→I, ı→i, ş→s, ğ→g, ü→u, ö→o, ç→c). A short all-capital word such as "IE" or "CS" is kept as an acronym.
String normalizeDepartment(String text) => asciiOnly(text)
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map(_normalizeDepartmentWord)
    .join(' ');

String _normalizeDepartmentWord(String word) {
  final isAcronym =
      word.length <= 4 &&
      word == word.toUpperCase() &&
      word != word.toLowerCase();
  if (isAcronym) return word;
  final first = String.fromCharCode(word.runes.first);
  final rest = String.fromCharCodes(word.runes.skip(1));
  return '${first.toUpperCase()}${rest.toLowerCase()}';
}

/// Replaces Turkish letters with English ones: "İŞLETME" and "isletme" are the
/// same text, "Mühendisliği" becomes "Muhendisligi" and "Sabancı" becomes
/// "Sabanci". Department names and university names are compared this way.
String asciiOnly(String text) {
  const from = 'çÇğĞıİöÖşŞüÜ';
  const to = 'cCgGiIoOsSuU';
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index == -1 ? char : to[index]);
  }
  return buffer.toString();
}
