import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/providers/app_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

Post sample(String id, String uid, {bool optedIn = false}) => Post.fromMap({
  ...fakePost(id, 'host', title: id).toMap(),
  'authorId': uid,
  'showInMatches': optedIn,
}, id);

void main() {
  testWidgets('Home ratings update when a post is deleted', (tester) async {
    final repo = FakePostRepository([
      fakePost('id', 'tu-delft', ratings: {RatingCategory.housing: 4}),
    ]);
    await pumpApp(tester, path: '/', postRepository: repo);
    expect(find.text('4.0 · 1 post'), findsOneWidget);
    await repo.deletePost('id');
    await tester.pumpAndSettle();
    expect(find.text('4.0 · 1 post'), findsNothing);
  });

  test('Only opted-in authors appear once per university and department', () {
    final posts = [
      sample('private', 'a'),
      sample('first', 'b', optedIn: true),
      sample('second', 'b', optedIn: true),
    ];
    expect(Post.fromMap(posts.last.toMap(), 'copy').showInMatches, isTrue);
    final students = returnedAuthors(posts);
    expect(students.single.id, 'b');
    expect(students.single.hasContacts, isFalse);
  });

  test('Matches shows the author name and department with capital letters', () {
    final post = Post.fromMap({
      ...fakePost('lower', 'host', title: 'lower').toMap(),
      'authorId': 'c',
      'author': 'mehmet eren adiyaman',
      'major': 'computer science',
      'showInMatches': true,
    }, 'lower');
    final student = returnedAuthors([post]).single;
    expect(student.name, 'Mehmet Eren Adiyaman');
    expect(student.department, 'Computer Science');
  });

  testWidgets('My posts follows the session and live deletions', (
    tester,
  ) async {
    final repo = FakePostRepository([
      sample('Mine', 'test-user'),
      sample('Other', 'another'),
    ]);
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Other'), findsNothing);
    await repo.deletePost('Mine');
    await tester.pumpAndSettle();
    expect(find.text('You have not published any posts yet.'), findsOneWidget);
  });
}
