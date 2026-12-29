import 'dart:async';

import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/services/repositories/post_repository.dart';

/// In-memory PostRepository for post and University detail tests.
/// Streams emit the current list and again after every change, like
/// Firestore snapshots. [watchError] makes watchPosts and watchPost fail;
/// [actionError] makes createPost, updatePost, deletePost, addComment and
/// reportPost fail. Saved reports are kept in [reports].
class FakePostRepository implements PostRepository {
  FakePostRepository([List<Post> initial = const []])
    : posts = List.of(initial);

  final List<Post> posts;

  /// The comment is kept exactly as it was passed, so tests can check that
  /// an empty one is not sent.
  final List<
    ({String postId, String reporterId, String reason, String? comment})
  >
  reports = [];
  Object? watchError;
  Object? actionError;
  final _changes = StreamController<void>.broadcast(sync: true);

  Stream<T> _live<T>(T Function() read) => Stream.multi((listener) {
    final error = watchError;
    if (error != null) {
      listener.addError(error);
      return;
    }
    listener.add(read());
    final sub = _changes.stream.listen(
      (_) => listener.add(read()),
      onError: listener.addError,
    );
    listener.onCancel = sub.cancel;
  });

  /// Fails the open watch streams and every new one, like a lost connection.
  void failWatchers(Object error) {
    watchError = error;
    _changes.addError(error);
  }

  void _check() {
    final error = actionError;
    if (error != null) throw error;
  }

  Post? _find(String id) {
    for (final post in posts) {
      if (post.id == id) return post;
    }
    return null;
  }

  @override
  Stream<List<Post>> watchPosts({String? universityId, String? authorId}) =>
      _live(
        () => posts
            .where(
              (p) =>
                  (universityId == null || p.universityId == universityId) &&
                  (authorId == null || p.authorId == authorId),
            )
            .toList(),
      );

  @override
  Stream<Post?> watchPost(String id) => _live(() => _find(id));

  @override
  Future<String> createPost(Post post) async {
    _check();
    posts.insert(0, post);
    _changes.add(null);
    return post.id;
  }

  /// Keeps the stored author, university, date and comments, like the
  /// Firestore update that only writes the editable fields.
  @override
  Future<void> updatePost(Post post) async {
    _check();
    final index = posts.indexWhere((p) => p.id == post.id);
    if (index < 0) return;
    final old = posts[index];
    posts[index] = Post(
      id: old.id,
      universityId: old.universityId,
      universityName: old.universityName,
      title: post.title,
      author: old.author,
      authorId: old.authorId,
      showInMatches: post.showInMatches,
      term: post.term,
      major: post.major,
      program: post.program,
      courses: post.courses,
      ratings: post.ratings,
      tip: post.tip,
      createdAt: old.createdAt,
      comments: old.comments,
    );
    _changes.add(null);
  }

  @override
  Future<void> deletePost(String id) async {
    _check();
    posts.removeWhere((p) => p.id == id);
    _changes.add(null);
  }

  /// Removes the user's posts and the user's comments under other posts, like
  /// the Firestore cleanup used when an account is deleted.
  @override
  Future<void> deleteUserContent(String uid) async {
    _check();
    posts.removeWhere((p) => p.authorId == uid);
    for (var i = 0; i < posts.length; i++) {
      final old = posts[i];
      if (!old.comments.any((c) => c.authorId == uid)) continue;
      posts[i] = Post(
        id: old.id,
        universityId: old.universityId,
        universityName: old.universityName,
        title: old.title,
        author: old.author,
        authorId: old.authorId,
        showInMatches: old.showInMatches,
        term: old.term,
        major: old.major,
        program: old.program,
        courses: old.courses,
        ratings: old.ratings,
        tip: old.tip,
        createdAt: old.createdAt,
        comments: old.comments.where((c) => c.authorId != uid).toList(),
      );
    }
    _changes.add(null);
  }

  /// Replaces the post with a copy, so shared placeholder posts stay as
  /// they were for other tests.
  @override
  Future<void> addComment(String postId, Comment comment) async {
    _check();
    final index = posts.indexWhere((p) => p.id == postId);
    if (index < 0) return;
    final old = posts[index];
    posts[index] = Post(
      id: old.id,
      universityId: old.universityId,
      universityName: old.universityName,
      title: old.title,
      author: old.author,
      authorId: old.authorId,
      showInMatches: old.showInMatches,
      term: old.term,
      major: old.major,
      program: old.program,
      courses: old.courses,
      ratings: old.ratings,
      tip: old.tip,
      createdAt: old.createdAt,
      comments: [...old.comments, comment],
    );
    _changes.add(null);
  }

  /// Counts the comments the fake keeps on the post; [watchError] makes it
  /// fail like a read that cannot reach the server.
  @override
  Future<int> countComments(String postId) async {
    final error = watchError;
    if (error != null) throw error;
    return _find(postId)?.comments.length ?? 0;
  }

  @override
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  }) async {
    _check();
    reports.add((
      postId: postId,
      reporterId: reporterId,
      reason: reason,
      comment: comment,
    ));
  }
}

/// A post about [universityId] with the given category ratings.
Post fakePost(
  String id,
  String universityId, {
  String title = 'A post',
  String? authorId,
  Map<RatingCategory, int> ratings = const {},
}) => Post(
  id: id,
  universityId: universityId,
  universityName: universityId,
  title: title,
  author: 'Tester',
  authorId: authorId,
  term: 'Fall 2025',
  major: 'CS',
  program: ExchangeProgram.erasmus,
  courses: const [],
  ratings: ratings,
);
