import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/shared/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

Post _mine() => Post(
  id: 'p1',
  universityId: 'tu-delft',
  universityName: 'TU Delft',
  title: 'My first post',
  author: 'Tester',
  authorId: 'test-user',
  term: 'Fall 2025',
  major: 'Computer Science',
  program: ExchangeProgram.erasmus,
  courses: const ['Algorithms'],
  ratings: {for (final category in RatingCategory.values) category: 4},
);

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(AppTextField)),
  matching: find.byType(TextField),
);

Future<void> _save(WidgetTester tester) async {
  final save = find.widgetWithText(FilledButton, 'Save');
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A long title is not cut in the middle of an emoji', (
    tester,
  ) async {
    final repo = FakePostRepository([_mine()]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    await tester.enterText(_field('Tips'), '${'a' * 56}😀${'b' * 20}');
    await _save(tester);
    expect(tester.takeException(), isNull);
    expect(repo.posts.single.title, '${'a' * 56}😀...');
  });

  testWidgets('Tips and courses that are too long are not saved', (
    tester,
  ) async {
    final repo = FakePostRepository([_mine()]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    await tester.enterText(_field('Tips'), 'a' * 1001);
    await tester.enterText(_field('Courses taken'), 'b' * 301);
    await _save(tester);
    expect(find.text('Use at most 1000 characters.'), findsOneWidget);
    expect(find.text('Use at most 300 characters.'), findsOneWidget);
    expect(repo.posts.single.tip, isEmpty);
    await tester.enterText(_field('Tips'), 'a' * 1000);
    await tester.enterText(_field('Courses taken'), 'b' * 300);
    await _save(tester);
    expect(repo.posts.single.tip, hasLength(1000));
  });

  testWidgets('A comment stops at 500 characters', (tester) async {
    final repo = FakePostRepository([_mine()]);
    await pumpApp(tester, path: '/posts/p1', postRepository: repo);
    await tester.enterText(find.byType(TextField), 'a' * 600);
    await tester.pump();
    await tester.tap(find.byTooltip('Send comment'));
    await tester.pumpAndSettle();
    expect(repo.posts.single.comments.single.text, hasLength(500));
  });

  testWidgets('Saving with an error scrolls up to the field', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakePostRepository([_mine()]);
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    await tester.enterText(_field('Courses taken'), 'a' * 301);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    final error = find.text('Use at most 300 characters.').hitTestable();
    expect(error, findsNothing);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
  });
}
