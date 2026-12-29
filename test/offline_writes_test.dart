import 'dart:async';

import 'package:erasmus_hub/features/posts/post_error_message.dart';
import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/providers/post_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

const _noConnection = 'No connection. Try again when you are online.';

final _unavailable = FirebaseException(
  plugin: 'cloud_firestore',
  code: 'unavailable',
);

/// A complete post by the signed-in test user, so the edit form is valid.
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

void main() {
  test('PostProvider is not stuck loading after a failed write', () async {
    final repo = FakePostRepository([_mine()]);
    final provider = PostProvider(repo)..bind('test-user');
    addTearDown(provider.dispose);
    await Future<void>.delayed(Duration.zero);
    repo.actionError = _unavailable;
    const comment = Comment(id: 'c1', author: 'Tester', text: 'Hi');
    await expectLater(
      provider.createPost(_mine()),
      throwsA(isA<FirebaseException>()),
    );
    await expectLater(
      provider.addComment('p1', comment),
      throwsA(isA<FirebaseException>()),
    );
    expect(provider.isLoading, isFalse);
    expect(provider.myPosts, hasLength(1));
    // The same action works once the connection is back.
    repo.actionError = null;
    await provider.addComment('p1', comment);
    expect(repo.posts.single.comments.single.text, 'Hi');
  });

  test('Only connection problems get the no connection message', () {
    expect(postErrorMessage(_unavailable, 'Failed.'), _noConnection);
    expect(postErrorMessage(TimeoutException(''), 'Failed.'), _noConnection);
    expect(
      postErrorMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
        'Failed.',
      ),
      'Failed.',
    );
  });

  testWidgets('A comment that cannot be sent offline can be sent again', (
    tester,
  ) async {
    final repo = FakePostRepository([_mine()])..actionError = _unavailable;
    await pumpApp(tester, path: '/posts/p1', postRepository: repo);
    final send = find.widgetWithIcon(IconButton, Icons.send);
    await tester.enterText(find.byType(TextField), 'Is the rent high?');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text(_noConnection), findsOneWidget);
    expect(find.text('Is the rent high?'), findsOneWidget);
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    // The message covers the button until it closes.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    repo.actionError = null;
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.posts.single.comments.single.text, 'Is the rent high?');
  });

  testWidgets('Saving a post offline shows the message and stays open', (
    tester,
  ) async {
    final repo = FakePostRepository([_mine()])..actionError = _unavailable;
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text(_noConnection), findsOneWidget);
    expect(find.text('Edit post'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });

  testWidgets('Deleting a post offline keeps it and says why', (tester) async {
    final repo = FakePostRepository([_mine()])..actionError = _unavailable;
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    await tester.tap(find.byTooltip('Delete post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text(_noConnection), findsOneWidget);
    expect(find.text('My first post'), findsOneWidget);
    final button = find.widgetWithIcon(IconButton, Icons.delete_outline);
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
  });
}
