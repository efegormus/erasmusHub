import 'package:flutter/foundation.dart';

import '../../models/place.dart';

/// In-memory list of places shared by the Places and Add place screens.
/// Each session owns a fresh store.
class PlacesStore extends ValueNotifier<List<Place>> {
  PlacesStore([List<Place> initial = const []]) : super(List.of(initial));

  String? _uid;
  void bind(String? uid) {
    if (_uid != null && _uid != uid) value = [];
    _uid = uid;
  }

  void add(Place place) => value = [place, ...value];

  /// Returns the index the place had, so it can be restored with [insert].
  int remove(Place place) {
    final index = value.indexWhere((p) => p.id == place.id);
    if (index >= 0) value = [...value]..removeAt(index);
    return index;
  }

  void insert(int index, Place place) =>
      value = [...value]..insert(index.clamp(0, value.length), place);
}
