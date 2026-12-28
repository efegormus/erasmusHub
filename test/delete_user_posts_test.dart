import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';

Post _post(String id, String authorId, {List<Comment> comments = const []}) =>
    Post(
      id: id,
      universityId: 'tu-delft',
      universityName: 'TU Delft',
      title: 'Post $id',
      author: 'Author $authorId',
      authorId: authorId,
      term: 'Fall 2025',
      major: 'CS',
      program: ExchangeProgram.erasmus,
      courses: const [],
      ratings: const {},
      comments: comments,
    );

Comment _comment(String id, String authorId) =>
    Comment(id: id, author: 'Writer $authorId', text: 'Hi', authorId: authorId);

void main() {
  test('Deleting a user removes their posts with all comments under them', () async {
    final repo = FakePostRepository([
      _post('mine', 'me', comments: [_comment('c1', 'other')]),
      _post('theirs', 'other'),
    ]);
    await repo.deleteUserContent('me');
    expect(repo.posts.map((p) => p.id), ['theirs']);
  });

  test('Deleting a user removes their comments under other posts only', () async {
    final repo = FakePostRepository([
      _post(
        'theirs',
        'other',
        comments: [_comment('c1', 'me'), _comment('c2', 'other')],
      ),
    ]);
    await repo.deleteUserContent('me');
    final remaining = repo.posts.single.comments;
    expect(remaining.map((c) => c.id), ['c2']);
  });

  test('Content of other users and posts without comments stays', () async {
    final repo = FakePostRepository([_post('a', 'other'), _post('b', 'third')]);
    await repo.deleteUserContent('me');
    expect(repo.posts.map((p) => p.id), ['a', 'b']);
  });

  test('A failed cleanup reports the error and keeps the content', () async {
    final repo = FakePostRepository([_post('mine', 'me')])
      ..actionError = StateError('offline');
    await expectLater(repo.deleteUserContent('me'), throwsStateError);
    expect(repo.posts, hasLength(1));
  });
}
