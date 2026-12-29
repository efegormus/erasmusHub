import 'dart:async';

import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/services/repositories/place_repository.dart';

import '../../tool/seed_places.dart';

/// In-memory PlaceRepository for Places tests. Streams emit the current list
/// and again after every change, like Firestore snapshots. [watchError] makes
/// watchPlaces fail; [actionError] makes every write fail. Reviews keep the
/// place's ratingCount and ratingTotal in step, as the Firestore transaction
/// and rules do.
class FakePlaceRepository implements PlaceRepository {
  FakePlaceRepository([List<Place> initial = const []])
    : places = List.of(initial);

  /// The seed places, owned by [ownerId] (the default test user), each with
  /// the creator's review.
  factory FakePlaceRepository.withSeed({String ownerId = 'test-user'}) {
    final repository = FakePlaceRepository();
    for (final p in seedPlaces) {
      // Only the first Delft place belongs to the test user, so tests can
      // check that other people's places have no edit or delete button.
      final owner = p.id == 'demo-p1' ? ownerId : 'owner-${p.id}';
      repository.places.add(
        Place(
          id: p.id,
          name: p.name,
          city: p.city,
          category: p.category,
          ratingCount: p.ratingCount,
          ratingTotal: p.ratingTotal,
          addedBy: p.addedBy,
          ownerId: owner,
          comment: p.comment,
          mapsUrl: p.mapsUrl,
        ),
      );
      repository.reviews[p.id] = [
        PlaceReview(
          uid: owner,
          rating: p.ratingTotal,
          authorName: p.addedBy,
          comment: p.comment,
        ),
      ];
    }
    return repository;
  }

  final List<Place> places;

  /// Reviews by place id, newest first.
  final Map<String, List<PlaceReview>> reviews = {};
  Object? watchError;
  Object? actionError;

  /// Set to keep watchPlaces loading forever (loading state tests).
  bool neverEmit = false;
  final _changes = StreamController<void>.broadcast(sync: true);

  /// Makes every open stream fail, like a Firestore listener that breaks
  /// after its first list.
  void failStreams(Object error) => _changes.addError(error);
  var _nextId = 0;

  @override
  Stream<List<Place>> watchPlaces({required String city}) =>
      Stream.multi((listener) {
        if (neverEmit) return;
        final error = watchError;
        if (error != null) {
          listener.addError(error);
          return;
        }
        List<Place> read() => places.where((p) => p.city == city).toList();
        listener.add(read());
        final sub = _changes.stream.listen(
          (_) => listener.add(read()),
          onError: listener.addError,
        );
        listener.onCancel = sub.cancel;
      });

  @override
  Stream<List<PlaceReview>> watchReviews(String placeId) =>
      Stream.multi((listener) {
        List<PlaceReview> read() => List.of(reviews[placeId] ?? const []);
        listener.add(read());
        final sub = _changes.stream.listen(
          (_) => listener.add(read()),
          onError: listener.addError,
        );
        listener.onCancel = sub.cancel;
      });

  void _check() {
    final error = actionError;
    if (error != null) throw error;
  }

  int _index(String id) {
    final index = places.indexWhere((p) => p.id == id);
    if (index < 0) throw StateError('No place $id');
    return index;
  }

  @override
  Future<String> createPlace(Place place, PlaceReview ownerReview) async {
    _check();
    final id = 'new-${_nextId++}';
    places.insert(
      0,
      Place(
        id: id,
        name: place.name,
        city: place.city,
        category: place.category,
        ratingCount: 1,
        ratingTotal: ownerReview.rating,
        addedBy: place.addedBy,
        ownerId: place.ownerId,
        comment: place.comment,
        mapsUrl: place.mapsUrl,
      ),
    );
    reviews[id] = [ownerReview];
    _changes.add(null);
    return id;
  }

  @override
  Future<void> updatePlace(Place place) async {
    _check();
    final index = _index(place.id);
    final old = places[index];
    // Only the details change; ratings and comment stay, as in Firestore.
    places[index] = old.copyWith(
      name: place.name,
      city: place.city,
      category: place.category,
      mapsUrl: place.mapsUrl ?? '',
    );
    _changes.add(null);
  }

  @override
  Future<void> deletePlace(String id) async {
    _check();
    places.removeWhere((p) => p.id == id);
    reviews.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> deleteUserContent(String uid) async {
    _check();
    final owned = places.where((p) => p.ownerId == uid).map((p) => p.id);
    for (final id in owned.toList()) {
      await deletePlace(id);
    }
    for (final id in places.map((p) => p.id).toList()) {
      await deleteReview(id, uid);
    }
  }

  @override
  Future<void> saveReview(String placeId, PlaceReview review) async {
    _check();
    final index = _index(placeId);
    final place = places[index];
    final list = reviews.putIfAbsent(placeId, () => []);
    final oldIndex = list.indexWhere((r) => r.uid == review.uid);
    final oldRating = oldIndex < 0 ? 0 : list[oldIndex].rating;
    if (oldIndex >= 0) list.removeAt(oldIndex);
    list.insert(0, review);
    // The creator's first review replaces the old single rating.
    final legacy = place.ownerId == review.uid ? place.legacyRating : 0;
    places[index] = place.copyWith(
      ratingCount:
          place.ratingCount + (oldIndex < 0 ? 1 : 0) - (legacy > 0 ? 1 : 0),
      ratingTotal: place.ratingTotal - oldRating + review.rating - legacy,
      legacyRating: legacy > 0 ? 0 : null,
      comment: place.ownerId == review.uid ? review.comment : null,
    );
    _changes.add(null);
  }

  @override
  Future<void> deleteReview(String placeId, String uid) async {
    _check();
    final index = _index(placeId);
    final place = places[index];
    final list = reviews[placeId] ?? [];
    final oldIndex = list.indexWhere((r) => r.uid == uid);
    if (oldIndex < 0) return;
    final old = list.removeAt(oldIndex);
    places[index] = place.copyWith(
      ratingCount: place.ratingCount - 1,
      ratingTotal: place.ratingTotal - old.rating,
      comment: place.ownerId == uid ? '' : null,
    );
    _changes.add(null);
  }
}
