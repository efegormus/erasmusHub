/// A host university that students can browse, rate and write about.
class University {
  const University({
    required this.id,
    required this.name,
    required this.city,
    required this.country,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String city;
  final String country;

  /// Banner/thumbnail photo loaded with Image.network. Null shows a fallback.
  final String? imageUrl;

  /// Reads a universities/{id} document. Missing or wrongly typed fields fall
  /// back to empty values instead of throwing.
  factory University.fromMap(Map<String, dynamic> map, String id) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    final imageUrl = text('imageUrl');
    return University(
      id: id,
      name: text('name'),
      city: text('city'),
      country: text('country'),
      imageUrl: imageUrl.isEmpty ? null : imageUrl,
    );
  }

  /// name_lower is stored only for Firestore prefix search and duplicate checks.
  Map<String, dynamic> toMap() => {
    'name': name,
    'name_lower': normalizeName(name),
    'city': city,
    'country': country,
    if (imageUrl != null) 'imageUrl': imageUrl,
  };

  /// Lower case, trimmed, single spaces: "  TU   Delft " -> "tu delft".
  static String normalizeName(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// "Delft, Netherlands"
  String get location => '$city, $country';

  /// True when [query] appears in the name, city or country (case-insensitive).
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) ||
        city.toLowerCase().contains(q) ||
        country.toLowerCase().contains(q);
  }
}
