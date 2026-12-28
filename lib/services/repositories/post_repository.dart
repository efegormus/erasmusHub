import '../../models/comment.dart';
import '../../models/post.dart';

abstract interface class PostRepository {
  Stream<List<Post>> watchPosts({String? universityId, String? authorId});

  /// How many comments [postId] has. Lists use this because their posts are
  /// loaded without the comments subcollection.
  Future<int> countComments(String postId);

  Stream<Post?> watchPost(String id);
  Future<String> createPost(Post post);

  /// Saves the author's changes to an existing post. Only the editable
  /// fields change; authorId, universityId and createdAt stay as they are.
  Future<void> updatePost(Post post);
  Future<void> deletePost(String id);

  /// Removes everything [uid] wrote: their posts (with all of the comments
  /// under them) and their comments under other people's posts. Used when
  /// an account is deleted. It reads from the server, so it needs a
  /// connection and fails instead of working from a partial cache.
  Future<void> deleteUserContent(String uid);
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
