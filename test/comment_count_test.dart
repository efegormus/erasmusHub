import 'package:flutter_test/flutter_test.dart';

import 'fixtures/posts_data.dart';
import 'support/fake_post_repository.dart';

void main() {
  test('countComments counts the comments of one post', () async {
    final repo = FakePostRepository(placeholderPosts);
    expect(await repo.countComments('post1'), 2);
    expect(await repo.countComments('post2'), 5);
    expect(await repo.countComments('no-such-post'), 0);
  });

  test('countComments fails when the posts cannot be read', () async {
    final repo = FakePostRepository(placeholderPosts)
      ..watchError = Exception('offline');
    await expectLater(repo.countComments('post1'), throwsException);
  });
}
