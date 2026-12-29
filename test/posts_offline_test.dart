import 'package:erasmus_hub/providers/university_detail_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/posts_data.dart';
import 'support/fake_post_repository.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

final _unavailable = FirebaseException(
  plugin: 'cloud_firestore',
  code: 'unavailable',
);

/// Can still read its posts, but not count comments: Firestore answers the
/// first from the device and needs the server for the second.
class _OfflineCounts extends FakePostRepository {
  _OfflineCounts(super.initial);

  bool offline = false;

  @override
  Future<int> countComments(String postId) =>
      offline ? Future.error(_unavailable) : super.countComments(postId);
}

void main() {
  testWidgets('Post detail keeps the post and comments when a read fails', (
    tester,
  ) async {
    final repo = FakePostRepository(placeholderPosts);
    await pumpApp(tester, path: '/posts/post1', postRepository: repo);
    repo.failWatchers(_unavailable);
    await tester.pumpAndSettle();
    expect(find.text('Great courses, hard housing'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Comments (2)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Comments (2)'), findsOneWidget);
    expect(find.text('Could not load this post'), findsNothing);
  });

  testWidgets('My posts keeps the loaded posts when a read fails', (
    tester,
  ) async {
    final repo = FakePostRepository([
      fakePost('p1', 'tu-delft', title: 'My first post', authorId: 'test-user'),
    ]);
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    repo.failWatchers(_unavailable);
    await tester.pumpAndSettle();
    expect(find.text('My first post'), findsOneWidget);
    expect(find.text('Could not load your posts'), findsNothing);
  });

  test('Comment counts stay when counting fails later', () async {
    final repo = _OfflineCounts(placeholderPosts);
    final detail = UniversityDetailProvider(
      'tu-delft',
      FakeUniversityRepository.withPlaceholders(),
      repo,
    );
    addTearDown(detail.dispose);
    await pumpEventQueue();
    expect(detail.commentCount('post1'), 2);
    repo.offline = true;
    detail.reloadPosts();
    await pumpEventQueue();
    expect(detail.posts, isNotEmpty);
    expect(detail.commentCount('post1'), 2);
  });
}
