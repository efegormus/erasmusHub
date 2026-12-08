import '../../models/post.dart';

/// Average 1–5 rating of one category over [posts], or null when nobody
/// rated it (0 means the author skipped the category).
double? categoryAverageOf(List<Post> posts, RatingCategory category) {
  final values = posts
      .map((p) => p.ratingFor(category))
      .where((v) => v > 0)
      .toList();
  if (values.isEmpty) return null;
  return values.reduce((a, b) => a + b) / values.length;
}

/// Average over every rated category of every post, or null without ratings.
double? overallAverageOf(List<Post> posts) {
  final values = [
    for (final post in posts)
      for (final category in RatingCategory.values)
        if (post.ratingFor(category) > 0) post.ratingFor(category),
  ];
  if (values.isEmpty) return null;
  return values.reduce((a, b) => a + b) / values.length;
}
