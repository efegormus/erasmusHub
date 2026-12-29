import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/shared/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

/// A complete post about TU Delft written by [authorId]. pumpApp signs in
/// as 'test-user', so the default post belongs to the signed-in user.
Post _post({
  String id = 'p1',
  String authorId = 'test-user',
  bool showInMatches = false,
}) => Post(
  id: id,
  universityId: 'tu-delft',
  universityName: 'TU Delft',
  title: 'Great courses',
  author: 'Tester',
  authorId: authorId,
  showInMatches: showInMatches,
  term: 'Fall 2025',
  major: 'Computer Science',
  program: ExchangeProgram.erasmus,
  courses: const ['Algorithms', 'Databases'],
  ratings: {for (final category in RatingCategory.values) category: 4},
  tip: 'Great courses. Find housing early.',
  createdAt: DateTime(2025, 9, 1),
);

/// The text in the AppTextField whose label is [label].
String _fieldText(WidgetTester tester, String label) {
  final field = find.ancestor(
    of: find.text(label),
    matching: find.byType(AppTextField),
  );
  final input = find.descendant(of: field, matching: find.byType(TextField));
  return tester.widget<TextField>(input).controller!.text;
}

void main() {
  testWidgets('Edit post fills the form with the post', (tester) async {
    final repo = FakePostRepository([_post()]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    expect(find.text('Edit post'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Publish'), findsNothing);
    expect(find.text('TU Delft'), findsOneWidget);
    expect(find.text('Fall 2025'), findsOneWidget);
    expect(_fieldText(tester, 'Courses taken'), 'Algorithms, Databases');
    expect(_fieldText(tester, 'Tips'), 'Great courses. Find housing early.');
  });

  testWidgets('Saving the edit updates the post in the repository', (
    tester,
  ) async {
    final repo = FakePostRepository([_post()]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    await tester.enterText(
      find.widgetWithText(TextField, 'Algorithms, Databases'),
      'Algorithms, Compilers',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Great courses. Find housing early.'),
      'Bring a bike. Rent is high.',
    );
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = repo.posts.single;
    expect(saved.courses, ['Algorithms', 'Compilers']);
    expect(saved.tip, 'Bring a bike. Rent is high.');
    expect(saved.title, 'Bring a bike');
    // The fields that may not change stay as they were.
    expect(saved.authorId, 'test-user');
    expect(saved.universityId, 'tu-delft');
    expect(saved.createdAt, DateTime(2025, 9, 1));
    expect(find.text('Post updated.'), findsOneWidget);
  });

  testWidgets('Editing an older post keeps its Matches value', (tester) async {
    final repo = FakePostRepository([_post(showInMatches: true)]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    expect(find.textContaining('Matches'), findsNothing);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Post updated.'), findsOneWidget);
    expect(repo.posts.single.showInMatches, isTrue);
  });

  testWidgets('Only the author sees the edit button on Post detail', (
    tester,
  ) async {
    final repo = FakePostRepository([
      _post(),
      _post(id: 'p2', authorId: 'another'),
    ]);
    final router = await pumpApp(
      tester,
      path: '/posts/p2',
      postRepository: repo,
    );
    expect(find.byTooltip('Edit post'), findsNothing);
    router.go('/posts/p1');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit post'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit post'));
    await tester.pumpAndSettle();
    expect(find.text('Edit post'), findsOneWidget);
  });

  testWidgets('Someone else\'s post cannot be edited by its link', (
    tester,
  ) async {
    final repo = FakePostRepository([_post(authorId: 'another')]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    expect(find.text('You can only edit your own posts.'), findsOneWidget);
    expect(find.byType(Form), findsNothing);
  });

  testWidgets('My posts opens the edit form for a post', (tester) async {
    final repo = FakePostRepository([_post()]);
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    await tester.tap(find.byTooltip('Edit post'));
    await tester.pumpAndSettle();
    expect(find.text('Edit post'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });
}
