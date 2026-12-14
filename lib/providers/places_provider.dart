import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/place.dart';
import '../services/preferences_service.dart';
import '../services/repositories/place_repository.dart';

/// Places list for the selected city, the category filter, and the loading,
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
  List<Place> _places = const [];
  bool _isLoading = true;
  Object? _error;
  bool _disposed = false;

  String? get city => _city;

  /// Null means "All".
  PlaceCategory? get category => _category;

  /// Every place in [city], before the category filter.
  List<Place> get places => _places;

  /// Places in [city] that match [category].
  List<Place> get visiblePlaces => _category == null
      ? _places
      : _places.where((p) => p.category == _category).toList();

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

  /// Shows the list a new place was added to, with no category filter.
  Future<void> showCity(String city) async {
    await setCategory(null);
    await setCity(city);
  }

  void retry() => _subscribe();

  /// Saves a new place for the signed-in user and returns its id.
  /// Errors are passed on so the screen can show them.
  Future<String> addPlace({
    required String name,
    required String city,
    required PlaceCategory category,
    required int rating,
    required String addedBy,
    String comment = '',
    String imageUrl = '',
    String mapsUrl = '',
  }) {
    final uid = _uid;
    if (uid == null) {
      return Future.error(StateError('Sign in to add a place.'));
    }
    return _repository.createPlace(
      Place(
        id: '',
        name: name.trim(),
        city: city,
        category: category,
        rating: rating.toDouble(),
        addedBy: addedBy.trim().isEmpty ? 'Student' : addedBy.trim(),
        ownerId: uid,
        comment: comment.trim(),
        imageUrl: imageUrl.trim().isEmpty ? null : imageUrl.trim(),
        mapsUrl: mapsUrl.trim().isEmpty ? null : mapsUrl.trim(),
      ),
    );
  }

  /// Only the student who added a place can edit it.
  bool canEdit(Place place) => place.isOwnedBy(_uid);

  /// Saves the edited fields of the signed-in user's own place. The list
  /// updates from the Firestore stream. An empty link removes that link.
  Future<void> updatePlace(
    Place place, {
    required String name,
    required String city,
    required PlaceCategory category,
    required int rating,
    String comment = '',
    String imageUrl = '',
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
        rating: rating.toDouble(),
        comment: comment.trim(),
        imageUrl: imageUrl,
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
    return _repository.deletePlace(place.id);
  }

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
    if (_uid != null) {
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
              _error = error;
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
