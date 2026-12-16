import '../../models/comment.dart';
import '../../models/post.dart';

abstract interface class PostRepository {
  Stream<List<Post>> watchPosts({String? universityId, String? authorId});

  /// How many comments [postId] has. Lists use this because their posts are
  /// loaded without the comments subcollection.
  Future<int> countComments(String postId);

  Stream<Post?> watchPost(String id);
  Future<String> createPost(Post post);
  Future<void> deletePost(String id);
  Future<void> addComment(String postId, Comment comment);

  /// Saves a report about [postId] for moderators to review.
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
  });
}
