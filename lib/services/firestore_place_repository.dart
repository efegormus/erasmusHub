import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/place.dart';
import 'repositories/place_repository.dart';

/// Places live in places/{id} and reviews in places/{id}/reviews/{uid}.
/// Every signed-in user can read them and write their own review; only the
/// user whose uid is in ownerId can edit or delete a place. The place keeps
/// ratingCount and ratingTotal, and firestore.rules check that every review
/// write changes them by exactly the review's rating.
///
/// Without a connection Firestore keeps a plain write on the device and sends
/// it later, but its future only completes when the server answers. Saving a
/// place therefore stops waiting after [_writeWait]. Deleting a place and
/// changing a review must read from the server first, so they fail after
/// [_serverWait] instead of loading forever.
class FirestorePlaceRepository implements PlaceRepository {
  const FirestorePlaceRepository(this._db);
  final FirebaseFirestore _db;

  static const _writeWait = Duration(seconds: 4);
  static const _serverWait = Duration(seconds: 10);

  CollectionReference<Map<String, dynamic>> get _places =>
      _db.collection('places');

  CollectionReference<Map<String, dynamic>> _reviews(String placeId) =>
      _places.doc(placeId).collection('reviews');

  /// Live list for one city, newest first. Sorting happens here instead of
  /// with orderBy, so the query needs no composite index.
  @override
  Stream<List<Place>> watchPlaces({required String city}) => _places
      .where('city', isEqualTo: city)
      .snapshots()
      .map(
        (snap) =>
            snap.docs.map((doc) => Place.fromMap(doc.data(), doc.id)).toList()
              ..sort(newestPlaceFirst),
      );

  /// Firestore picks the document id; place.id is ignored. The place and
  /// its creator's review are written in one batch.
  @override
  Future<String> createPlace(Place place, PlaceReview ownerReview) async {
    final doc = _places.doc();
    final batch = _db.batch()
      ..set(doc, {
        ...place.toMap(),
        'ratingCount': 1,
        'ratingTotal': ownerReview.rating,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(doc.collection('reviews').doc(ownerReview.uid), {
        ...ownerReview.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit().timeout(_writeWait, onTimeout: () {});
    return doc.id;
  }

  /// Saves the edited details. ownerId, createdAt and the rating fields stay
  /// as they were, and a cleared Maps link is removed from the document.
  @override
  Future<void> updatePlace(Place place) => _places
      .doc(place.id)
      .update({
        ...place.toDetailsMap(),
        if (place.mapsUrl == null) 'mapsUrl': FieldValue.delete(),
      })
      .timeout(_writeWait, onTimeout: () {});

  /// Deletes the reviews and the place in one batch, so no review is left
  /// without its place. The reviews are read from the server because the
  /// device may have saved only some of them.
  @override
  Future<void> deletePlace(String id) => _deletePlace(id).timeout(_serverWait);

  Future<void> _deletePlace(String id) async {
    final reviews = await _reviews(id)
        .get(const GetOptions(source: Source.server));
    final batch = _db.batch();
    for (final doc in reviews.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_places.doc(id));
    await batch.commit();
  }

  /// Deletes the user's own places first, then goes through the remaining
  /// places and removes the user's review where there is one. Every review
  /// goes through [deleteReview], so the place's rating stays correct.
  @override
  Future<void> deleteUserContent(String uid) async {
    const server = GetOptions(source: Source.server);
    final own = await _places.where('ownerId', isEqualTo: uid).get(server);
    for (final doc in own.docs) {
      await deletePlace(doc.id);
    }
    final others = await _places.get(server);
    for (final place in others.docs) {
      final review = await _reviews(place.id).doc(uid).get(server);
      if (review.exists) await deleteReview(place.id, uid);
    }
  }

  @override
  Stream<List<PlaceReview>> watchReviews(String placeId) => _reviews(placeId)
      .snapshots()
      .map(
        (snap) =>
            snap.docs
                .map((doc) => PlaceReview.fromMap(doc.data(), doc.id))
                .toList()
              ..sort(newestReviewFirst),
      );

  @override
  Future<void> saveReview(String placeId, PlaceReview review) =>
      _saveReview(placeId, review).timeout(_serverWait);

  Future<void> _saveReview(
    String placeId,
    PlaceReview review,
  ) => _db.runTransaction((tx) async {
    final placeRef = _places.doc(placeId);
    final reviewRef = _reviews(placeId).doc(review.uid);
    final place = await tx.get(placeRef);
    final old = await tx.get(reviewRef);
    final data = place.data();
    if (data == null) throw StateError('This place was deleted.');
    final count = _int(data['ratingCount']);
    final total = _int(data['ratingTotal']);
    final oldRating = old.exists ? _int(old.data()!['rating']) : 0;
    final isOwner = data['ownerId'] == review.uid;
    tx.update(placeRef, {
      'ratingCount': old.exists ? count : count + 1,
      'ratingTotal': total - oldRating + review.rating,
      if (isOwner) 'comment': review.comment,
      // A place saved before reviews keeps the creator's rating in
      // 'rating'. Their first real review replaces it.
      if (isOwner && data.containsKey('rating')) 'rating': FieldValue.delete(),
    });
    if (old.exists) {
      tx.update(reviewRef, {
        ...review.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      tx.set(reviewRef, {
        ...review.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  });

  @override
  Future<void> deleteReview(String placeId, String uid) =>
      _deleteReview(placeId, uid).timeout(_serverWait);

  Future<void> _deleteReview(String placeId, String uid) => _db.runTransaction((
    tx,
  ) async {
    final placeRef = _places.doc(placeId);
    final reviewRef = _reviews(placeId).doc(uid);
    final place = await tx.get(placeRef);
    final old = await tx.get(reviewRef);
    final data = place.data();
    if (data == null || !old.exists) return;
    tx.update(placeRef, {
      'ratingCount': _int(data['ratingCount']) - 1,
      'ratingTotal': _int(data['ratingTotal']) - _int(old.data()!['rating']),
      if (data['ownerId'] == uid) 'comment': '',
    });
    tx.delete(reviewRef);
  });
}

/// The raw stored number, 0 when missing. Matches the defaults that
/// firestore.rules use, so the transaction and the rules agree.
int _int(Object? value) => value is int ? value : 0;

/// A place that was just added has no server time yet (null), so it is
/// treated as the newest.
int newestPlaceFirst(Place a, Place b) =>
    _newestFirst(a.createdAt, b.createdAt);

int newestReviewFirst(PlaceReview a, PlaceReview b) =>
    _newestFirst(a.updatedAt ?? a.createdAt, b.updatedAt ?? b.createdAt);

int _newestFirst(DateTime? ad, DateTime? bd) {
  if (ad == null && bd == null) return 0;
  if (ad == null) return -1;
  if (bd == null) return 1;
  return bd.compareTo(ad);
}
