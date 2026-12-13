import 'package:cloud_firestore/cloud_firestore.dart';

import 'comment.dart';
import 'exchange_experience.dart';

/// The six rating categories shown on a post and in the New post form.
enum RatingCategory {
  costOfLiving('Cost of living'),
  courseDifficulty('Course difficulty'),
  professors('Professors'),
  housing('Housing'),
  safety('Safety'),
  socialLife('Social life');

  const RatingCategory(this.label);
  final String label;
}

/// An exchange experience post about one host university.
class Post {
  Post({
    required this.id,
    required this.universityId,
    required this.universityName,
    required this.title,
    required this.author,
    this.authorId,
    this.showInMatches = false,
    required this.term,
    required this.major,
    required this.program,
    required this.courses,
    required this.ratings,
    this.tip = '',
    this.createdAt,
    List<Comment>? comments,
  }) : comments = comments ?? [];

  final String id;
  final String universityId;
  final String universityName;
  final String title;
  final String author;

  /// Stable account identifier used to filter the current user's posts.
  final String? authorId;
  final bool showInMatches;

  /// e.g. "Fall 2025"
  final String term;
  final String major;
  final ExchangeProgram program;
  final List<String> courses;

  /// 1-5 stars per category, 0 means the author did not rate it.
  final Map<RatingCategory, int> ratings;
  final String tip;

  /// Set by the server when the post is created. Null until then.
  final DateTime? createdAt;

  /// Mutable on purpose: the add-comment field appends to it (UI only).
  final List<Comment> comments;

  int ratingFor(RatingCategory category) => ratings[category] ?? 0;

  /// Reads a posts/{id} document. Comments live in the posts/{id}/comments
  /// subcollection, so they are passed in separately. Missing or wrongly
  /// typed fields fall back to empty values instead of throwing.
  factory Post.fromMap(
    Map<String, dynamic> map,
    String id, {
    List<Comment>? comments,
  }) {
    String text(String key) {
      final value = map[key];
      return value is String ? value : '';
    }

    final rawRatings = map['ratings'];
    final ratings = <RatingCategory, int>{};
    if (rawRatings is Map) {
      for (final category in RatingCategory.values) {
        final value = rawRatings[category.name];
        if (value is num) ratings[category] = value.round().clamp(0, 5);
      }
    }

    final rawCourses = map['courses'];
    final rawCreatedAt = map['createdAt'];
    final authorId = map['authorId'];

    return Post(
      id: id,
      universityId: text('universityId'),
      universityName: text('universityName'),
      title: text('title'),
      author: text('author'),
      showInMatches: map['showInMatches'] == true,
      authorId: authorId is String ? authorId : null,
      term: text('term'),
      major: text('major'),
      program:
          ExchangeProgram.values.asNameMap()[map['program']] ??
          ExchangeProgram.exchange,
      courses: rawCourses is List
          ? rawCourses.whereType<String>().toList()
          : <String>[],
      ratings: ratings,
      tip: text('tip'),
      createdAt: rawCreatedAt is Timestamp ? rawCreatedAt.toDate() : null,
      comments: comments,
    );
  }

  /// Fields stored in posts/{id}. id and comments are not stored here;
  /// ratings are saved as {"costOfLiving": 4, ...} (`Map<String, num>`).
  Map<String, dynamic> toMap() => {
    'universityId': universityId,
    'universityName': universityName,
    'title': title,
    'author': author,
    'authorId': authorId,
    if (showInMatches) 'showInMatches': true,
    'term': term,
    'major': major,
    'program': program.name,
    'courses': courses,
    'ratings': <String, num>{
      for (final entry in ratings.entries) entry.key.name: entry.value,
    },
    'tip': tip,
    if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
  };
}
