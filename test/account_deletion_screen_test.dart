import 'package:erasmus_hub/core/router/app_routes.dart';
import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

const _session = AuthSession(
  uid: 'u1',
  email: 'utku.batmaz@sabanciuniv.edu',
  emailVerified: true,
);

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

Place _place(String id, String ownerId) => Place(
  id: id,
  name: 'Place $id',
  city: 'Delft',
  category: PlaceCategory.cafe,
  ratingCount: 2,
  ratingTotal: 8,
  addedBy: 'Someone',
  ownerId: ownerId,
);

Future<void> _startDeleting(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.ensureVisible(find.text('Edit profile'));
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Delete account'));
  await tester.tap(find.text('Delete account'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    ),
    'secret-123',
  );
  await tester.pump();
  await tester.tap(find.text('Delete'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Deleting the account also removes posts, comments and places', (
    tester,
  ) async {
    final auth = FakeAuthRepository(initialSession: _session);
    addTearDown(auth.dispose);
    final profiles = FakeProfileRepository();
    addTearDown(profiles.dispose);
    final posts = FakePostRepository([
      _post('mine', 'u1'),
      _post(
        'theirs',
        'other',
        comments: [
          Comment(id: 'c1', author: 'Me', text: 'Hi', authorId: 'u1'),
          Comment(id: 'c2', author: 'Other', text: 'Hello', authorId: 'other'),
        ],
      ),
    ]);
    final places = FakePlaceRepository([_place('mine', 'u1'), _place('x', 'other')])
      ..reviews['mine'] = [
        const PlaceReview(uid: 'u1', rating: 4, authorName: 'Me'),
        const PlaceReview(uid: 'other', rating: 4, authorName: 'Other'),
      ]
      ..reviews['x'] = [
        const PlaceReview(uid: 'u1', rating: 4, authorName: 'Me'),
        const PlaceReview(uid: 'other', rating: 4, authorName: 'Other'),
      ];
    final router = await pumpApp(
      tester,
      path: AppRoutes.profile,
      authRepository: auth,
      profileRepository: profiles,
      postRepository: posts,
      placeRepository: places,
    );
    await _startDeleting(tester);
    expect(auth.calls, ['reauthenticate', 'deleteAccount']);
    expect(profiles.current, isNull);
    expect(posts.posts.map((p) => p.id), ['theirs']);
    expect(posts.posts.single.comments.map((c) => c.id), ['c2']);
    expect(places.places.map((p) => p.id), ['x']);
    expect(places.places.single.ratingCount, 1);
    expect(router.state.uri.path, AppRoutes.login);
  });

  testWidgets('Without a connection nothing is deleted and the user is told', (
    tester,
  ) async {
    final auth = FakeAuthRepository(initialSession: _session);
    addTearDown(auth.dispose);
    final profiles = FakeProfileRepository();
    addTearDown(profiles.dispose);
    final posts = FakePostRepository([_post('mine', 'u1')])
      ..actionError = FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    final router = await pumpApp(
      tester,
      path: AppRoutes.profile,
      authRepository: auth,
      profileRepository: profiles,
      postRepository: posts,
    );
    await _startDeleting(tester);
    expect(
      find.text('No connection. Try again when you are online.'),
      findsOneWidget,
    );
    expect(auth.calls, ['reauthenticate']);
    expect(profiles.current, isNotNull);
    expect(posts.posts, hasLength(1));
    expect(router.state.uri.path, AppRoutes.editProfile);
    // The button works again, so the user can retry.
    expect(
      tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Delete account'),
      ).onPressed,
      isNotNull,
    );
  });

  testWidgets('Any other data failure shows a general message', (tester) async {
    final auth = FakeAuthRepository(initialSession: _session);
    addTearDown(auth.dispose);
    final profiles = FakeProfileRepository();
    addTearDown(profiles.dispose);
    final places = FakePlaceRepository()..actionError = StateError('boom');
    await pumpApp(
      tester,
      path: AppRoutes.profile,
      authRepository: auth,
      profileRepository: profiles,
      placeRepository: places,
    );
    await _startDeleting(tester);
    expect(
      find.text('Could not delete all your data. Please try again.'),
      findsOneWidget,
    );
    expect(auth.calls, ['reauthenticate']);
    expect(profiles.current, isNotNull);
  });
}
