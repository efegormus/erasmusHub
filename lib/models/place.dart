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

/// A place in an exchange city, rated by students.
/// Stored in places/{id}. Each student's rating and comment is a
/// [PlaceReview] in places/{id}/reviews/{uid}; the place keeps the number of
/// reviews and the sum of their ratings so the list can show the average
/// without reading every review.
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.city,
    required this.category,
    required this.addedBy,
    this.ratingCount = 0,
    this.ratingTotal = 0,
    this.legacyRating = 0,
    this.ownerId = '',
    this.comment = '',
    this.mapsUrl,
    this.createdAt,
  }) : assert(ratingCount >= 0),
       assert(ratingTotal >= ratingCount && ratingTotal <= ratingCount * 5);

  final String id;
  final String name;
  final String city;
  final PlaceCategory category;

  /// Number of ratings, including [legacyRating]. Each rating is a whole
  /// number from 1 to 5.
  final int ratingCount;

  /// Sum of the ratings, including [legacyRating].
  final int ratingTotal;

  /// The creator's rating on a place saved before reviews existed (the old
  /// 'rating' field, rounded), or 0. Such a place has no review document for
  /// its creator, so the app shows this rating and [comment] as the
  /// creator's review until the creator saves it as a real review.
  final int legacyRating;

  bool get hasLegacyReview => legacyRating > 0;

  /// The creator's old rating and comment as a review, for places saved
  /// before reviews existed. Null for every other place.
  PlaceReview? get legacyReview => hasLegacyReview
      ? PlaceReview(
          uid: ownerId,
          rating: legacyRating,
          authorName: addedBy.isEmpty ? 'Student' : addedBy,
          comment: comment,
          createdAt: createdAt,
        )
      : null;

  /// Average rating between 1 and 5, or 0 when nobody has rated it yet.
  /// With one review it is that review's whole number.
  double get rating => ratingCount == 0 ? 0 : ratingTotal / ratingCount;

  bool get hasRatings => ratingCount > 0;

  /// "4" for one review, "4.3" for an average of several, "–" for none.
  String get ratingLabel => ratingCount == 0
      ? '–'
      : ratingCount == 1
      ? '$ratingTotal'
      : rating.toStringAsFixed(1);

  /// Display name of the student who added the place.
  final String addedBy;

  /// Firebase uid of the student who added the place. Only this user may
  /// delete it (checked in the UI and in firestore.rules).
  final String ownerId;

  /// Comment of the student who added the place, shown on the card.
  /// Kept in sync with that student's review. Empty when not set.
  final String comment;

  /// Optional Google Maps link (google.com/maps or maps.app.goo.gl).
  final String? mapsUrl;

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

    var count = _wholeNumber(map['ratingCount']);
    var total = _wholeNumber(map['ratingTotal']);
    if (count < 0 || total < count || total > count * 5) {
      count = 0;
      total = 0;
    }
    // Places saved before reviews have the creator's rating in 'rating' and
    // no review document for the creator. It counts as one more rating.
    final old = map['rating'];
    final legacy = old is num && old.isFinite ? old.round().clamp(0, 5) : 0;
    if (legacy > 0) {
      count += 1;
      total += legacy;
    }
    final mapsUrl = text('mapsUrl');
    final createdAt = map['createdAt'];
    return Place(
      id: id,
      name: text('name'),
      city: text('city'),
      category: PlaceCategory.fromName(map['category']) ?? PlaceCategory.cafe,
      ratingCount: count,
      ratingTotal: total,
      legacyRating: legacy,
      addedBy: text('addedBy'),
      ownerId: text('ownerId'),
      comment: text('comment'),
      mapsUrl: mapsUrl.isEmpty ? null : mapsUrl,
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
    'ratingCount': ratingCount,
    'ratingTotal': ratingTotal,
    'addedBy': addedBy,
    'ownerId': ownerId,
    'comment': comment,
    if (mapsUrl != null) 'mapsUrl': mapsUrl,
  };

  /// The fields the owner changes on the Edit place form. Ratings and the
  /// comment change only through reviews.
  Map<String, dynamic> toDetailsMap() => {
    'name': name,
    'city': city,
    'category': category.name,
    if (mapsUrl != null) 'mapsUrl': mapsUrl,
  };

  /// Copy with the fields a student can edit. Pass an empty string to clear
  /// [mapsUrl].
  Place copyWith({
    String? name,
    String? city,
    PlaceCategory? category,
    int? ratingCount,
    int? ratingTotal,
    int? legacyRating,
    String? comment,
    String? mapsUrl,
  }) {
    String? link(String? value, String? current) =>
        value == null ? current : (value.trim().isEmpty ? null : value.trim());
    return Place(
      id: id,
      name: name ?? this.name,
      city: city ?? this.city,
      category: category ?? this.category,
      ratingCount: ratingCount ?? this.ratingCount,
      ratingTotal: ratingTotal ?? this.ratingTotal,
      legacyRating: legacyRating ?? this.legacyRating,
      addedBy: addedBy,
      ownerId: ownerId,
      comment: comment ?? this.comment,
      mapsUrl: link(mapsUrl, this.mapsUrl),
      createdAt: createdAt,
    );
  }

  bool isOwnedBy(String? uid) =>
      uid != null && uid.isNotEmpty && ownerId == uid;
}

int _wholeNumber(Object? value) =>
    value is num && value.isFinite ? value.round() : 0;

DateTime? _timestampToDate(Object? value) {
  try {
    // cloud_firestore Timestamp has toDate().
    final date = (value as dynamic)?.toDate();
    return date is DateTime ? date : null;
  } catch (_) {
    return null;
  }
}

/// One student's rating and comment for a place. Stored in
/// places/{placeId}/reviews/{uid}, so every student has at most one review
/// per place and can change it later.
class PlaceReview {
  const PlaceReview({
    required this.uid,
    required this.rating,
    required this.authorName,
    this.comment = '',
    this.createdAt,
    this.updatedAt,
  }) : assert(rating >= 1 && rating <= 5);

  /// Firebase uid of the reviewer; also the document id.
  final String uid;

  /// Whole number of stars, 1 to 5. Only an average can have decimals.
  final int rating;

  /// Display name of the reviewer.
  final String authorName;

  /// Optional comment. Empty when not set.
  final String comment;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const maxCommentLength = 500;

  /// Reads a review document. A rating outside 1–5 is clamped so one bad
  /// document cannot crash the list.
  factory PlaceReview.fromMap(Map<String, dynamic> map, String uid) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    DateTime? date(Object? value) => value is DateTime
        ? value
        : value is String
        ? DateTime.tryParse(value)
        : _timestampToDate(value);

    final author = text('author');
    return PlaceReview(
      uid: uid,
      rating: _wholeNumber(map['rating']).clamp(1, 5),
      authorName: author.isEmpty ? 'Student' : author,
      comment: text('comment'),
      createdAt: date(map['createdAt']),
      updatedAt: date(map['updatedAt']),
    );
  }

  /// The times are left out: the repository sets them with the server time.
  /// Field names follow firestore.rules (authorId, author).
  Map<String, dynamic> toMap() => {
    'authorId': uid,
    'author': authorName,
    'rating': rating,
    'comment': comment,
  };
}
