import 'package:erasmus_hub/features/home/university_ratings.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';

void main() {
  test('averages skip categories an author did not rate', () {
    final posts = [
      fakePost('a', 'x', ratings: {RatingCategory.housing: 2}),
      fakePost('b', 'x', ratings: {RatingCategory.housing: 0}),
      fakePost('c', 'x', ratings: {RatingCategory.housing: 4}),
    ];
    expect(categoryAverageOf(posts, RatingCategory.housing), 3);
    expect(categoryAverageOf(posts, RatingCategory.safety), isNull);
    expect(overallAverageOf(posts), 3);
  });

  test('no posts means no average', () {
    expect(overallAverageOf(const []), isNull);
  });
}
