import '../core/data/posts_data.dart';
import '../models/comment.dart';
import '../models/post.dart';
import 'repositories/post_repository.dart';

/// Stand-in PostRepository over the in-memory placeholder posts, so screens
/// can already call the PostRepository interface. Replace it with the
/// Firestore implementation in AppProviders once that exists.
///
/// The post screens still edit placeholderPosts directly, so streams emit the
/// current list once; callers re-listen to pick up changes.
class PlaceholderPostRepository implements PostRepository {
  const PlaceholderPostRepository();

  @override
  Stream<List<Post>> watchPosts({String? universityId, String? authorId}) =>
      Stream.multi((listener) {
        listener.add(
          placeholderPosts
              .where(
                (p) =>
                    (universityId == null || p.universityId == universityId) &&
                    (authorId == null || p.authorId == authorId),
              )
              .toList(),
        );
      });

  @override
  Stream<Post?> watchPost(String id) =>
      Stream.multi((listener) => listener.add(postById(id)));

  @override
  Future<String> createPost(Post post) async {
    placeholderPosts.insert(0, post);
    return post.id;
  }

  @override
  Future<void> deletePost(String id) async =>
      placeholderPosts.removeWhere((p) => p.id == id);

  @override
  Future<void> addComment(String postId, Comment comment) async =>
      postById(postId)?.comments.add(comment);
}
