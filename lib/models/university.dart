/// A host university that students can browse, rate and write about.
class University {
  const University({
    required this.id,
    required this.name,
    required this.city,
    required this.country,
    this.imageUrl,
    this.approved = true,
    this.createdBy,
  });

  final String id;
  final String name;
  final String city;
  final String country;

  /// Banner/thumbnail photo loaded with Image.network. Null shows a fallback.
  final String? imageUrl;

  /// False until an admin sets it to true in the Firebase console. Documents
  /// seeded before this field existed count as approved.
  final bool approved;

  /// UID of the student who added it; null for seeded universities.
  final String? createdBy;

  /// Universities waiting for approval are shown only to their creator.
  bool isVisibleTo(String? uid) =>
      approved || (uid != null && createdBy == uid);

  /// Reads a universities/{id} document. Missing or wrongly typed fields fall
  /// back to empty values instead of throwing.
  factory University.fromMap(Map<String, dynamic> map, String id) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    final imageUrl = text('imageUrl');
    final createdBy = text('createdBy');
    return University(
      id: id,
      name: text('name'),
      city: text('city'),
      country: text('country'),
      imageUrl: imageUrl.isEmpty ? null : imageUrl,
      approved: !map.containsKey('approved') || map['approved'] == true,
      createdBy: createdBy.isEmpty ? null : createdBy,
    );
  }

  /// name_lower is stored only for Firestore prefix search and duplicate checks.
  Map<String, dynamic> toMap() => {
    'name': name,
    'name_lower': normalizeName(name),
    'city': city,
    'country': country,
    if (imageUrl != null) 'imageUrl': imageUrl,
    'approved': approved,
    if (createdBy != null) 'createdBy': createdBy,
  };

  /// Lower case, trimmed, single spaces: "  TU   Delft " -> "tu delft".
  static String normalizeName(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// "Delft, Netherlands"
  String get location => '$city, $country';
}
