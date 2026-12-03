import '../../models/comment.dart';
import '../../models/post.dart';

abstract interface class PostRepository {
  Stream<List<Post>> watchPosts({String? universityId, String? authorId});
  Stream<Post?> watchPost(String id);
  Future<String> createPost(Post post);
  Future<void> deletePost(String id);
  Future<void> addComment(String postId, Comment comment);
}
