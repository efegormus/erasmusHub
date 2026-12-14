import '../../models/place.dart';

abstract interface class PlaceRepository {
  Stream<List<Place>> watchPlaces({required String city});
  Future<String> createPlace(Place place);
  Future<void> updatePlace(Place place);
  Future<void> deletePlace(String id);
}
