import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/services/repositories/post_repository.dart';

/// In-memory PostRepository for University detail tests.
/// [watchError] makes watchPosts fail (posts error state).
class FakePostRepository implements PostRepository {
  FakePostRepository([List<Post> initial = const []])
    : posts = List.of(initial);

  final List<Post> posts;
  Object? watchError;

  @override
  Stream<List<Post>> watchPosts({String? universityId, String? authorId}) =>
      Stream.multi((listener) {
        final error = watchError;
        if (error != null) {
          listener.addError(error);
          return;
        }
        listener.add(
          posts
              .where(
                (p) =>
                    (universityId == null || p.universityId == universityId) &&
                    (authorId == null || p.authorId == authorId),
              )
              .toList(),
        );
      });

  @override
  Stream<Post?> watchPost(String id) => Stream.multi((listener) {
    for (final post in posts) {
      if (post.id == id) return listener.add(post);
    }
    listener.add(null);
  });

  @override
  Future<String> createPost(Post post) async {
    posts.insert(0, post);
    return post.id;
  }

  @override
  Future<void> deletePost(String id) async =>
      posts.removeWhere((p) => p.id == id);

  @override
  Future<void> addComment(String postId, Comment comment) async {}
}

/// A post about [universityId] with the given category ratings.
Post fakePost(
  String id,
  String universityId, {
  String title = 'A post',
  Map<RatingCategory, int> ratings = const {},
}) => Post(
  id: id,
  universityId: universityId,
  universityName: universityId,
  title: title,
  author: 'Tester',
  term: 'Fall 2025',
  major: 'CS',
  program: ExchangeProgram.erasmus,
  courses: const [],
  ratings: ratings,
);
