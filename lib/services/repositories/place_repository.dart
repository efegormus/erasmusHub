import '../../models/place.dart';

abstract interface class PlaceRepository {
  Stream<List<Place>> watchPlaces({required String city});

  /// Saves a new place together with its creator's review, so the place
  /// starts with one rating. Returns the new place id.
  Future<String> createPlace(Place place, PlaceReview ownerReview);

  /// Saves the owner's edits to name, city, category and Maps link.
  Future<void> updatePlace(Place place);

  /// Deletes the place and all of its reviews.
  Future<void> deletePlace(String id);

  /// Removes everything [uid] added: their places (with all reviews on
  /// them) and their reviews on other people's places, taking each review
  /// out of that place's rating. Used when an account is deleted. It reads
  /// from the server, so it needs a connection and fails instead of working
  /// from a partial cache.
  Future<void> deleteUserContent(String uid);

  /// Reviews of one place, newest first.
  Stream<List<PlaceReview>> watchReviews(String placeId);

  /// Adds or replaces the review of [review.uid] and updates the place's
  /// rating count and total in the same transaction. When the reviewer
  /// added the place, the place comment follows the review comment.
  Future<void> saveReview(String placeId, PlaceReview review);

  /// Removes the review of [uid] and takes it out of the place's rating.
  Future<void> deleteReview(String placeId, String uid);
}
