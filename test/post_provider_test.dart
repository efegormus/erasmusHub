import 'dart:async';

import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/providers/post_provider.dart';
import 'package:erasmus_hub/services/repositories/post_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePostRepository implements PostRepository {
  final controller = StreamController<List<Post>>.broadcast();
  String? watchedAuthorId;
  Post? created;
  Post? updated;
  String? deletedId;
  (String, Comment)? addedComment;

  @override
  Stream<List<Post>> watchPosts({String? universityId, String? authorId}) {
    watchedAuthorId = authorId;
    return controller.stream;
  }

  @override
  Stream<Post?> watchPost(String id) => Stream.value(null);

  @override
  Future<String> createPost(Post post) async {
    created = post;
    return 'new-id';
  }

  @override
  Future<void> updatePost(Post post) async => updated = post;

  @override
  Future<void> deletePost(String id) async => deletedId = id;

  @override
  Future<void> deleteUserContent(String uid) async {}

  @override
  Future<void> addComment(String postId, Comment comment) async =>
      addedComment = (postId, comment);

  @override
  Future<int> countComments(String postId) async => postId == 'p1' ? 3 : 0;

  @override
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  }) async {}
}

Post _post(String id) => Post(
  id: id,
  universityId: 'tu-delft',
  universityName: 'TU Delft',
  title: 'A post',
  author: 'İbrahim',
  authorId: 'u1',
  term: 'Fall 2025',
  major: 'CS',
  program: ExchangeProgram.erasmus,
  courses: const [],
  ratings: const {RatingCategory.housing: 4},
);

Future<void> _tick() => Future<void>.delayed(Duration.zero);

void main() {
  test('loads only the signed-in user\'s posts', () async {
    final repo = _FakePostRepository();
    final provider = PostProvider(repo)..bind('u1');
    expect(provider.isLoading, isTrue);
    expect(repo.watchedAuthorId, 'u1');
    repo.controller.add([_post('p1')]);
    await _tick();
    expect(provider.isLoading, isFalse);
    expect(provider.myPosts.single.id, 'p1');
    provider.dispose();
  });

  test('empty when the user has no posts', () async {
    final repo = _FakePostRepository();
    final provider = PostProvider(repo)..bind('u1');
    repo.controller.add([]);
    await _tick();
    expect(provider.isEmpty, isTrue);
    provider.dispose();
  });

  test('error is kept, and cleared when signed out', () async {
    final repo = _FakePostRepository();
    final provider = PostProvider(repo)..bind('u1');
    repo.controller.addError(Exception('denied'));
    await _tick();
    expect(provider.error, isNotNull);
    expect(provider.isLoading, isFalse);
    provider.bind(null);
    expect(provider.error, isNull);
    expect(provider.myPosts, isEmpty);
    expect(provider.isEmpty, isFalse);
    provider.dispose();
  });

  test('actions are passed to the repository', () async {
    final repo = _FakePostRepository();
    final provider = PostProvider(repo);
    expect(await provider.createPost(_post('draft')), 'new-id');
    expect(repo.created?.title, 'A post');
    await provider.updatePost(_post('p1'));
    expect(repo.updated?.id, 'p1');
    await provider.deletePost('p1');
    expect(repo.deletedId, 'p1');
    await provider.addComment(
      'p1',
      const Comment(id: '', author: 'Efe', text: 'Nice'),
    );
    expect(repo.addedComment?.$1, 'p1');
    expect(repo.addedComment?.$2.text, 'Nice');
    provider.dispose();
  });

  test('comment counts come from the repository', () async {
    final provider = PostProvider(_FakePostRepository());
    expect(await provider.countComments('p1'), 3);
    expect(await provider.countComments('other'), 0);
    provider.dispose();
  });
}
