import 'dart:async';

import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/services/repositories/place_repository.dart';

import '../../tool/seed_places.dart';

/// In-memory PlaceRepository for Places tests. Streams emit the current list
/// and again after every change, like Firestore snapshots. [watchError] makes
/// watchPlaces fail; [actionError] makes createPlace and deletePlace fail.
class FakePlaceRepository implements PlaceRepository {
  FakePlaceRepository([List<Place> initial = const []])
    : places = List.of(initial);

  /// The seed places, owned by [ownerId] (the default test user).
  factory FakePlaceRepository.withSeed({String ownerId = 'test-user'}) =>
      FakePlaceRepository([
        for (final p in seedPlaces)
          Place(
            id: p.id,
            name: p.name,
            city: p.city,
            category: p.category,
            rating: p.rating,
            addedBy: p.addedBy,
            // Only the first Delft place belongs to the test user, so tests
            // can check that other people's places have no delete button.
            ownerId: p.id == 'demo-p1' ? ownerId : 'someone-else',
            comment: p.comment,
            // The seed data has no photos, so one place gets a photo link to
            // test the network thumbnail next to the logo fallback.
            imageUrl:
                p.imageUrl ??
                (p.id == 'demo-p1' ? 'https://example.com/dok-coffee.jpg' : null),
            mapsUrl: p.mapsUrl,
          ),
      ]);

  final List<Place> places;
  Object? watchError;
  Object? actionError;

  /// Set to keep watchPlaces loading forever (loading state tests).
  bool neverEmit = false;
  final _changes = StreamController<void>.broadcast(sync: true);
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
        final sub = _changes.stream.listen((_) => listener.add(read()));
        listener.onCancel = sub.cancel;
      });

  void _check() {
    final error = actionError;
    if (error != null) throw error;
  }

  @override
  Future<String> createPlace(Place place) async {
    _check();
    final id = 'new-${_nextId++}';
    places.insert(
      0,
      Place(
        id: id,
        name: place.name,
        city: place.city,
        category: place.category,
        rating: place.rating,
        addedBy: place.addedBy,
        ownerId: place.ownerId,
        comment: place.comment,
        imageUrl: place.imageUrl,
        mapsUrl: place.mapsUrl,
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> updatePlace(Place place) async {
    _check();
    final index = places.indexWhere((p) => p.id == place.id);
    if (index < 0) throw StateError('No place ${place.id}');
    places[index] = place;
    _changes.add(null);
  }

  @override
  Future<void> deletePlace(String id) async {
    _check();
    places.removeWhere((p) => p.id == id);
    _changes.add(null);
  }
}
