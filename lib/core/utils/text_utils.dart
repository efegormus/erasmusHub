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
/// case. A short all-capital word such as "IE" or "CS" is kept as an acronym.
String normalizeDepartment(String text) => text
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
  final lower = word.replaceAll('İ', 'i').toLowerCase();
  return _capitalizeWord(lower);
}
