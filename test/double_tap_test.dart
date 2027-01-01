import 'package:erasmus_hub/features/auth/login_screen.dart';
import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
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

/// Every write takes a second, so a second tap lands while it is running.
class _SlowPosts extends FakePostRepository {
  _SlowPosts() : super([_mine()]);

  final calls = <String>[];

  Future<void> _slow(String call) {
    calls.add(call);
    return Future<void>.delayed(const Duration(seconds: 1));
  }

  @override
  Future<void> addComment(String postId, Comment comment) async {
    await _slow('comment');
    await super.addComment(postId, comment);
  }

  @override
  Future<void> updatePost(Post post) => _slow('update');

  @override
  Future<void> deletePost(String id) => _slow('delete');

  @override
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  }) => _slow('report');
}

/// Two taps at the same place, 80 ms apart.
Future<void> _doubleTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final at = tester.getCenter(finder);
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 80));
}

void main() {
  testWidgets('Tapping Send twice adds one comment', (tester) async {
    final repo = _SlowPosts();
    await pumpApp(tester, path: '/posts/p1', postRepository: repo);
    await tester.enterText(find.byType(TextField), 'Is the rent high?');
    await tester.pump();
    await _doubleTap(tester, find.byTooltip('Send comment'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(repo.calls, ['comment']);
    expect(repo.posts.single.comments, hasLength(1));
  });

  testWidgets('Tapping Save twice updates the post once', (tester) async {
    final repo = _SlowPosts();
    await pumpApp(tester, path: '/posts/p1/edit', postRepository: repo);
    await _doubleTap(tester, find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(repo.calls, ['update']);
  });

  testWidgets('Tapping Report twice sends one report and keeps the post open', (
    tester,
  ) async {
    final repo = _SlowPosts();
    await pumpApp(tester, path: '/posts/p1', postRepository: repo);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spam'));
    await tester.pumpAndSettle();
    await _doubleTap(tester, find.widgetWithText(FilledButton, 'Report'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(repo.calls, ['report']);
    expect(find.text('My first post'), findsOneWidget);
  });

  testWidgets('Tapping Delete twice deletes once and stays on My posts', (
    tester,
  ) async {
    final repo = _SlowPosts();
    await pumpApp(tester, path: '/profile/posts', postRepository: repo);
    await tester.tap(find.byTooltip('Delete post'));
    await tester.pumpAndSettle();
    await _doubleTap(tester, find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(repo.calls, ['delete']);
    expect(find.text('My posts'), findsOneWidget);
  });

  testWidgets('Back after signing out does not show the old screen', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'test-user',
        email: 'student@mit.edu',
        emailVerified: true,
      ),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/',
      authRepository: auth,
      postRepository: _SlowPosts(),
    );
    router.push('/posts/p1');
    await tester.pumpAndSettle();
    expect(find.text('My first post'), findsOneWidget);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('My first post'), findsNothing);
  });
}
