import '../../models/comment.dart';
import '../../models/post.dart';

abstract interface class PostRepository {
  Stream<List<Post>> watchPosts({String? universityId, String? authorId});
  Stream<Post?> watchPost(String id);
  Future<String> createPost(Post post);
  Future<void> deletePost(String id);
  Future<void> addComment(String postId, Comment comment);

  /// Saves a report about [postId] for moderators to review. [comment] is
  /// the user's optional explanation; an empty one is not saved.
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  });
}
