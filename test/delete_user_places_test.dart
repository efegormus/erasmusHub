import 'package:erasmus_hub/models/place.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_place_repository.dart';

Place _place(String id, String ownerId, {int count = 1, int total = 5}) => Place(
  id: id,
  name: 'Place $id',
  city: 'Delft',
  category: PlaceCategory.cafe,
  ratingCount: count,
  ratingTotal: total,
  addedBy: 'Someone',
  ownerId: ownerId,
);

PlaceReview _review(String uid, int rating) =>
    PlaceReview(uid: uid, rating: rating, authorName: 'Name $uid', comment: '');

void main() {
  test('Deleting a user removes their places with all reviews on them', () async {
    final repo = FakePlaceRepository([_place('mine', 'me'), _place('other', 'x')])
      ..reviews['mine'] = [_review('me', 5), _review('x', 3)]
      ..reviews['other'] = [_review('x', 5)];
    await repo.deleteUserContent('me');
    expect(repo.places.map((p) => p.id), ['other']);
    expect(repo.reviews.containsKey('mine'), isFalse);
  });

  test('Their review on another place is removed from that place rating', () async {
    final repo = FakePlaceRepository([_place('other', 'x', count: 2, total: 9)])
      ..reviews['other'] = [_review('me', 4), _review('x', 5)];
    await repo.deleteUserContent('me');
    final place = repo.places.single;
    expect(place.ratingCount, 1);
    expect(place.ratingTotal, 5);
    expect(repo.reviews['other']!.map((r) => r.uid), ['x']);
  });

  test('Places and reviews of other users stay as they were', () async {
    final repo = FakePlaceRepository([_place('other', 'x')])
      ..reviews['other'] = [_review('x', 5)];
    await repo.deleteUserContent('me');
    expect(repo.places.single.ratingCount, 1);
    expect(repo.reviews['other'], hasLength(1));
  });

  test('A failed cleanup reports the error and keeps the places', () async {
    final repo = FakePlaceRepository([_place('mine', 'me')])
      ..actionError = StateError('offline');
    await expectLater(repo.deleteUserContent('me'), throwsStateError);
    expect(repo.places, hasLength(1));
  });
}
