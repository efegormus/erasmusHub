/// Category of a place rated by students (wireframe page 11).
enum PlaceCategory {
  cafe('Café'),
  food('Food'),
  sights('Sights'),
  nightlife('Nightlife');

  const PlaceCategory(this.label);
  final String label;

  /// Stored in Firestore by [name]; unknown values return null.
  static PlaceCategory? fromName(Object? value) =>
      value is String ? PlaceCategory.values.asNameMap()[value] : null;
}

/// A place in an exchange city, rated by a student.
/// Stored in places/{id}.
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.city,
    required this.category,
    required this.rating,
    required this.addedBy,
    this.ownerId = '',
    this.comment = '',
    this.imageUrl,
    this.createdAt,
  }) : assert(rating >= 0 && rating <= 5);

  final String id;
  final String name;
  final String city;
  final PlaceCategory category;

  /// Average rating between 0 and 5.
  final double rating;

  /// Display name of the student who added the place.
  final String addedBy;

  /// Firebase uid of the student who added the place. Only this user may
  /// delete it (checked in the UI and in firestore.rules).
  final String ownerId;

  /// Optional comment. Empty when not set.
  final String comment;

  /// Network photo for the card thumbnail; the local logo is shown when it
  /// is missing or fails to load.
  final String? imageUrl;

  /// Set by the server when the place is saved. Null until then.
  final DateTime? createdAt;

  /// Reads a places/{id} document. Missing or wrongly typed fields fall back
  /// to safe defaults instead of throwing, so one bad document cannot crash
  /// the Places list.
  factory Place.fromMap(Map<String, dynamic> map, String id) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    final rating = map['rating'];
    final imageUrl = text('imageUrl');
    final createdAt = map['createdAt'];
    return Place(
      id: id,
      name: text('name'),
      city: text('city'),
      category: PlaceCategory.fromName(map['category']) ?? PlaceCategory.cafe,
      rating: rating is num ? rating.toDouble().clamp(0, 5).toDouble() : 0,
      addedBy: text('addedBy'),
      ownerId: text('ownerId'),
      comment: text('comment'),
      imageUrl: imageUrl.isEmpty ? null : imageUrl,
      // Firestore returns a Timestamp; checked by name so this model stays
      // free of the Firebase SDK.
      createdAt: createdAt is DateTime
          ? createdAt
          : createdAt is String
          ? DateTime.tryParse(createdAt)
          : _timestampToDate(createdAt),
    );
  }

  /// createdAt is left out on purpose: the repository sets it with the
  /// server time.
  Map<String, dynamic> toMap() => {
    'name': name,
    'city': city,
    'category': category.name,
    'rating': rating,
    'addedBy': addedBy,
    'ownerId': ownerId,
    'comment': comment,
    if (imageUrl != null) 'imageUrl': imageUrl,
  };

  bool isOwnedBy(String? uid) =>
      uid != null && uid.isNotEmpty && ownerId == uid;
}

DateTime? _timestampToDate(Object? value) {
  try {
    // cloud_firestore Timestamp has toDate().
    final date = (value as dynamic)?.toDate();
    return date is DateTime ? date : null;
  } catch (_) {
    return null;
  }
}
