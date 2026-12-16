import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/comment.dart';
import '../models/post.dart';
import '../services/repositories/post_repository.dart';

/// Holds the signed-in user's own posts (My posts) with their loading, empty
/// and error states, and passes post actions on to the PostRepository.
/// Screens read this provider and never talk to Firestore directly.
class PostProvider extends ChangeNotifier {
  PostProvider(this._repository);

  final PostRepository _repository;
  StreamSubscription<List<Post>>? _subscription;
  String? _uid;
  List<Post> _myPosts = const [];
  bool _isLoading = false;
  Object? _error;
  bool _disposed = false;

  /// Posts written by the signed-in user, newest first.
  List<Post> get myPosts => _myPosts;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  /// Signed in, finished loading, but the user has no posts yet.
  bool get isEmpty =>
      _uid != null && !_isLoading && _error == null && _myPosts.isEmpty;

  /// Called whenever the signed-in user changes. Null means signed out.
  void bind(String? uid) {
    if (uid == _uid) return;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _uid = uid;
    _myPosts = const [];
    _error = null;
    _isLoading = uid != null;
    if (uid != null) {
      try {
        _subscription = _repository.watchPosts(authorId: uid).listen(
          (posts) {
            _myPosts = posts;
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
    }
    // bind runs while the provider tree builds, so notify after the frame work.
    scheduleMicrotask(_notify);
  }

  /// Restarts the subscription after an error.
  void retry() {
    final uid = _uid;
    if (uid == null) return;
    _uid = null;
    bind(uid);
  }

  /// Live view of one post with its comments, for Post detail.
  Stream<Post?> watchPost(String id) => _repository.watchPost(id);

  /// Saves a new post and returns the id Firestore gave it.
  Future<String> createPost(Post post) => _repository.createPost(post);

  /// Saves the author's changes to an existing post.
  Future<void> updatePost(Post post) => _repository.updatePost(post);

  Future<void> deletePost(String id) => _repository.deletePost(id);

  Future<void> addComment(String postId, Comment comment) =>
      _repository.addComment(postId, comment);

  /// How many comments [postId] has, for the post cards in lists.
  Future<int> countComments(String postId) =>
      _repository.countComments(postId);

  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  }) => _repository.reportPost(
    postId: postId,
    reporterId: reporterId,
    reason: reason,
    comment: comment,
  );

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
