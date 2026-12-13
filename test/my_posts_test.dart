import 'package:erasmus_hub/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

/// A post by [uid]; the title is the id so the list shows it.
Post mine(String id, {String uid = 'test-user'}) => Post.fromMap({
  ...fakePost(id, 'tu-delft', title: id).toMap(),
  'authorId': uid,
}, id);

Future<void> tapDelete(WidgetTester tester, {required String confirm}) async {
  await tester.tap(find.byTooltip('Delete post'));
  await tester.pumpAndSettle();
  expect(find.text('Delete this post?'), findsOneWidget);
  await tester.tap(find.text(confirm));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Deleting a post asks first and keeps it on Cancel', (
    tester,
  ) async {
    final repo = FakePostRepository([mine('My first post')]);
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    await tapDelete(tester, confirm: 'Cancel');
    expect(repo.posts, hasLength(1));
    expect(find.text('My first post'), findsOneWidget);
    await tapDelete(tester, confirm: 'Delete');
    expect(repo.posts, isEmpty);
    expect(find.text('Post deleted.'), findsOneWidget);
    expect(find.text('You have not published any posts yet.'), findsOneWidget);
  });

  testWidgets('A failed delete shows an error and keeps the post', (
    tester,
  ) async {
    final repo = FakePostRepository([mine('My first post')]);
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    repo.actionError = Exception('denied');
    await tapDelete(tester, confirm: 'Delete');
    expect(
      find.text('Could not delete your post. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('My first post'), findsOneWidget);
  });

  testWidgets('My posts shows only my posts, an error and a retry', (
    tester,
  ) async {
    final repo = FakePostRepository([
      mine('My first post'),
      mine('Someone else', uid: 'another'),
    ])..watchError = Exception('offline');
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    expect(find.text('Could not load your posts'), findsOneWidget);
    repo.watchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('My first post'), findsOneWidget);
    expect(find.text('Someone else'), findsNothing);
  });
}