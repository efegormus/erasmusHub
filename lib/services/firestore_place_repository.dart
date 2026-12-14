import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/place.dart';
import 'repositories/place_repository.dart';

/// Places live in places/{id}. Every signed-in user can read them; only the
/// user whose uid is in ownerId can delete one (see firestore.rules).
class FirestorePlaceRepository implements PlaceRepository {
  const FirestorePlaceRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _places =>
      _db.collection('places');

  /// Live list for one city, newest first. Sorting happens here instead of
  /// with orderBy, so the query needs no composite index.
  @override
  Stream<List<Place>> watchPlaces({required String city}) => _places
      .where('city', isEqualTo: city)
      .snapshots()
      .map(
        (snap) =>
            snap.docs.map((doc) => Place.fromMap(doc.data(), doc.id)).toList()
              ..sort(_newestFirst),
      );

  /// Firestore picks the document id; place.id is ignored.
  @override
  Future<String> createPlace(Place place) async {
    final doc = _places.doc();
    await doc.set({
      ...place.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Saves the edited fields. ownerId and createdAt stay as they were, and a
  /// cleared photo or Maps link is removed from the document.
  @override
  Future<void> updatePlace(Place place) => _places.doc(place.id).update({
    ...place.toMap(),
    if (place.imageUrl == null) 'imageUrl': FieldValue.delete(),
    if (place.mapsUrl == null) 'mapsUrl': FieldValue.delete(),
  });

  @override
  Future<void> deletePlace(String id) => _places.doc(id).delete();
}

/// A place that was just added has no server time yet (null), so it is
/// treated as the newest.
int _newestFirst(Place a, Place b) {
  final ad = a.createdAt, bd = b.createdAt;
  if (ad == null && bd == null) return 0;
  if (ad == null) return -1;
  if (bd == null) return 1;
  return bd.compareTo(ad);
}
