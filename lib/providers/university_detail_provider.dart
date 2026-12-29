import 'dart:async';

import 'package:flutter/foundation.dart';

import '../features/home/university_ratings.dart';
import '../models/post.dart';
import '../models/university.dart';
import '../services/repositories/post_repository.dart';
import '../services/repositories/university_repository.dart';

/// One university document plus the posts written about it, for the
/// University detail screen. The university and its posts load separately,
/// so a failing posts query still shows the header.
class UniversityDetailProvider extends ChangeNotifier {
  UniversityDetailProvider(this.universityId, this._universities, this._posts) {
    load();
  }

  final String universityId;
  final UniversityRepository _universities;
  final PostRepository _posts;
  StreamSubscription<List<Post>>? _postsSubscription;
  bool _disposed = false;

  University? _university;
  bool _isLoading = true;
  Object? _error;

  List<Post> _postList = const [];
  bool _postsLoading = true;
  Object? _postsError;
  Map<String, int> _commentCounts = const {};

  University? get university => _university;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  /// Loaded without error, but universities/{id} does not exist.
  bool get notFound => !_isLoading && _error == null && _university == null;

  List<Post> get posts => _postList;
  bool get postsLoading => _postsLoading;
  Object? get postsError => _postsError;

  /// Comments of one post; null until it was counted once.
  int? commentCount(String postId) => _commentCounts[postId];

  double? get overallAverage => overallAverageOf(_postList);
  double? categoryAverage(RatingCategory category) =>
      categoryAverageOf(_postList, category);

  /// Loads the university document and (re)starts the posts listener.
  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _notify();
    reloadPosts();
    try {
      _university = await _universities.getUniversity(universityId);
    } catch (error) {
      _error = error;
    }
    _isLoading = false;
    _notify();
  }

  /// Re-listens to the posts, e.g. after returning from Write post.
  void reloadPosts() {
    unawaited(_postsSubscription?.cancel());
    _postsLoading = true;
    _postsError = null;
    try {
      _postsSubscription = _posts
          .watchPosts(universityId: universityId)
          .listen(
            (posts) {
              _postList = posts;
              _postsError = null;
              _postsLoading = false;
              _notify();
              unawaited(_countComments(posts));
            },
            onError: (Object error, StackTrace stack) {
              _postsError = error;
              _postsLoading = false;
              _notify();
            },
          );
    } catch (error) {
      _postsError = error;
      _postsLoading = false;
    }
    _notify();
  }

  /// Comments live in a subcollection, so the post list does not contain them.
  /// The old numbers stay on screen until the new ones arrive, and also when
  /// counting fails, e.g. without a connection.
  Future<void> _countComments(List<Post> posts) async {
    final counts = {..._commentCounts};
    await Future.wait([
      for (final post in posts)
        () async {
          try {
            counts[post.id] = await _posts.countComments(post.id);
          } catch (_) {
            // The card keeps its last number or leaves it out.
          }
        }(),
    ]);
    // A newer list has already started its own count.
    if (_disposed || !identical(posts, _postList)) return;
    _commentCounts = counts;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_postsSubscription?.cancel());
    super.dispose();
  }
}
