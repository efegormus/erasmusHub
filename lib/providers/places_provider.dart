import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/preferences_service.dart';
import '../services/repositories/place_repository.dart';

/// How the Places list is ordered.
enum PlaceSort {
  newest('Newest'),
  topRated('Top rated');

  const PlaceSort(this.label);
  final String label;
}

/// Places list for the selected city, the category filter, the sort order
/// and the loading,
/// empty and error states. The Places and Add place screens share this one
/// provider, so a place added on one screen appears on the other at once.
/// Screens never talk to Firestore directly.
///
/// Data flow: Firestore places collection -> FirestorePlaceRepository
/// (Place.fromMap) -> PlacesProvider -> context.watch in PlacesScreen.
class PlacesProvider extends ChangeNotifier {
  PlacesProvider(this._repository, this._preferences) {
    ready = _restoreFilter();
  }

  final PlaceRepository _repository;
  final PreferencesService _preferences;

  /// Completes when the saved city and category have been read.
  late final Future<void> ready;

  StreamSubscription<List<Place>>? _subscription;
  String? _uid;
  bool _filterRestored = false;

  /// Null until a city is restored from preferences or picked on screen.
  String? _city;
  PlaceCategory? _category;
  PlaceSort _sort = PlaceSort.newest;
  List<Place> _places = const [];
  bool _isLoading = true;
  Object? _error;
  final Set<String> _deleting = {};
  bool _disposed = false;

  /// True once the saved city and category have been read. Until then [city]
  /// is null even when a city was saved.
  bool get isFilterRestored => _filterRestored;

  String? get city => _city;

  /// Null means "All".
  PlaceCategory? get category => _category;

  PlaceSort get sort => _sort;

  /// Every place in [city], before the category filter.
  List<Place> get places => _places;

  /// Places in [city] that match [category], in [sort] order. The
  /// repository already sends them newest first.
  List<Place> get visiblePlaces {
    final list = _category == null
        ? List.of(_places)
        : _places.where((p) => p.category == _category).toList();
    if (_sort != PlaceSort.topRated) return list;
    // List.sort is not stable, so the original position breaks ties and
    // equal places stay newest first.
    final position = {for (var i = 0; i < list.length; i++) list[i].id: i};
    return list..sort((a, b) {
      final byRating = _topRated(a, b);
      return byRating != 0
          ? byRating
          : position[a.id]!.compareTo(position[b.id]!);
    });
  }

  /// Highest average first; with the same average, more reviews first.
  /// Places nobody has rated go last.
  static int _topRated(Place a, Place b) {
    final byAverage = b.rating.compareTo(a.rating);
    return byAverage != 0 ? byAverage : b.ratingCount.compareTo(a.ratingCount);
  }

  bool get isLoading => _isLoading;
  Object? get error => _error;

  /// Finished loading without an error, but nothing matches the filter.
  bool get isEmpty => !_isLoading && _error == null && visiblePlaces.isEmpty;

  /// uid of the signed-in user, used to show the delete button only on
  /// places this user added.
  String? get currentUid => _uid;

  bool canDelete(Place place) => place.isOwnedBy(_uid);

  /// Called whenever the signed-in user changes. Null means signed out:
  /// the listener stops because Firestore would only answer
  /// permission-denied.
  void bindUser(String? uid) {
    if (uid == _uid && (_subscription != null || uid == null)) return;
    _uid = uid;
    if (uid == null) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _places = const [];
      _error = null;
      _isLoading = true;
    } else if (_filterRestored) {
      _subscribe(notify: false);
    }
    // bindUser runs while the provider tree builds, so notify afterwards.
    scheduleMicrotask(_notify);
  }

  Future<void> setCity(String city) async {
    if (city == _city) return;
    _city = city;
    _subscribe();
    await _save(() => _preferences.writePlacesCity(city));
  }

  Future<void> setCategory(PlaceCategory? category) async {
    if (category == _category) return;
    _category = category;
    _notify();
    await _save(() => _preferences.writePlacesCategory(category?.name));
  }

  void setSort(PlaceSort sort) {
    if (sort == _sort) return;
    _sort = sort;
    _notify();
  }

  /// Shows the list a new place was added to, with no category filter.
  Future<void> showCity(String city) async {
    await setCategory(null);
    await setCity(city);
  }

  void retry() => _subscribe();

  /// Saves a new place for the signed-in user, with the user's rating and
  /// comment as its first review, and returns its id.
  /// Errors are passed on so the screen can show them.
  Future<String> addPlace({
    required String name,
    required String city,
    required PlaceCategory category,
    required int rating,
    required String addedBy,
    String comment = '',
    String mapsUrl = '',
  }) {
    final uid = _uid;
    if (uid == null) {
      return Future.error(StateError('Sign in to add a place.'));
    }
    if (rating < 1 || rating > 5) {
      return Future.error(ArgumentError.value(rating, 'rating', '1 to 5'));
    }
    final author = _authorName(addedBy);
    return _repository.createPlace(
      Place(
        id: '',
        name: name.trim(),
        city: city,
        category: category,
        ratingCount: 1,
        ratingTotal: rating,
        addedBy: author,
        ownerId: uid,
        comment: comment.trim(),
        mapsUrl: mapsUrl.trim().isEmpty ? null : mapsUrl.trim(),
      ),
      PlaceReview(
        uid: uid,
        rating: rating,
        authorName: author,
        comment: comment.trim(),
      ),
    );
  }

  /// Reviews of one place for the detail screen, newest first.
  Stream<List<PlaceReview>> watchReviews(String placeId) =>
      _repository.watchReviews(placeId);

  /// Adds or changes the signed-in user's review. Anyone signed in can
  /// review any place, including places other students added.
  Future<void> saveReview(
    Place place, {
    required int rating,
    required String authorName,
    String comment = '',
  }) {
    final uid = _uid;
    if (uid == null) {
      return Future.error(StateError('Sign in to rate a place.'));
    }
    if (rating < 1 || rating > 5) {
      return Future.error(ArgumentError.value(rating, 'rating', '1 to 5'));
    }
    return _repository.saveReview(
      place.id,
      PlaceReview(
        uid: uid,
        rating: rating,
        authorName: _authorName(authorName),
        comment: comment.trim(),
      ),
    );
  }

  /// Removes the signed-in user's review of [place].
  Future<void> deleteReview(Place place) {
    final uid = _uid;
    if (uid == null) {
      return Future.error(StateError('Sign in to change your review.'));
    }
    return _repository.deleteReview(place.id, uid);
  }

  static String _authorName(String name) =>
      name.trim().isEmpty ? 'Student' : name.trim();

  /// Only the student who added a place can edit it.
  bool canEdit(Place place) => place.isOwnedBy(_uid);

  /// Saves the edited details of the signed-in user's own place. The list
  /// updates from the Firestore stream. An empty link removes that link.
  /// The owner changes their rating and comment through their review.
  Future<void> updatePlace(
    Place place, {
    required String name,
    required String city,
    required PlaceCategory category,
    String mapsUrl = '',
  }) {
    if (!canEdit(place)) {
      return Future.error(StateError('You can only edit your own places.'));
    }
    return _repository.updatePlace(
      place.copyWith(
        name: name.trim(),
        city: city,
        category: category,
        mapsUrl: mapsUrl,
      ),
    );
  }

  /// Deletes a place the signed-in user added. The list updates from the
  /// Firestore stream, so nothing is removed by hand here.
  Future<void> deletePlace(Place place) {
    if (!canDelete(place)) {
      return Future.error(StateError('You can only delete your own places.'));
    }
    if (!_deleting.add(place.id)) return Future.value();
    _notify();
    return _repository.deletePlace(place.id).whenComplete(() {
      _deleting.remove(place.id);
      _notify();
    });
  }

  /// True while [place] is being deleted, so it cannot be deleted twice.
  bool isDeleting(Place place) => _deleting.contains(place.id);

  Future<void> _restoreFilter() async {
    try {
      final city = await _preferences.readPlacesCity();
      final category = await _preferences.readPlacesCategory();
      _city ??= city;
      _category = PlaceCategory.fromName(category);
    } catch (_) {
      // A broken preference store keeps the default filter.
    }
    _filterRestored = true;
    if (_disposed) return;
    // Without a saved city there is nothing to load yet, but the screen still
    // has to know that the filter was read so it can pick the first city.
    if (_uid != null && _city != null) {
      _subscribe();
    } else {
      _notify();
    }
  }

  // Changing the city replaces the subscription, so a slow answer for the old
  // city can never overwrite the list for the new one.
  void _subscribe({bool notify = true}) {
    if (_uid == null || !_filterRestored || _city == null) return;
    unawaited(_subscription?.cancel());
    _isLoading = true;
    _error = null;
    _places = const [];
    try {
      _subscription = _repository
          .watchPlaces(city: _city!)
          .listen(
            (places) {
              _places = places;
              _error = null;
              _isLoading = false;
              _notify();
            },
            onError: (Object error, StackTrace stack) {
              // Keep a list that is already on screen when a later read
              // fails, for example because the connection was lost.
              if (_places.isEmpty) _error = error;
              _isLoading = false;
              _notify();
            },
          );
    } catch (error) {
      // A repository that fails to start must show an error, not crash.
      _error = error;
      _isLoading = false;
    }
    if (notify) _notify();
  }

  Future<void> _save(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {
      // The filter still works for this session if saving fails.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
