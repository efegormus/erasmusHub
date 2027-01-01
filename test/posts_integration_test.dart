import 'fixtures/posts_data.dart';
import 'fixtures/profile_data.dart';

import 'package:erasmus_hub/core/utils/post_permissions.dart';
import 'package:erasmus_hub/features/posts/add_exchange_screen.dart';
import 'package:erasmus_hub/features/posts/new_post_screen.dart';
import 'package:erasmus_hub/features/posts/post_detail_screen.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_connectivity_service.dart';
import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

import 'package:go_router/go_router.dart';

Future<GoRouter> open(WidgetTester tester, String path) =>
    pumpApp(tester, path: path);

/// Opens [path] as a signed-in user whose profile lives in [profiles].
Future<GoRouter> openSignedIn(
  WidgetTester tester,
  String path,
  FakeProfileRepository profiles,
) {
  final auth = FakeAuthRepository(
    initialSession: const AuthSession(
      uid: 'u1',
      email: 'utku.batmaz@sabanciuniv.edu',
      emailVerified: true,
    ),
  );
  addTearDown(auth.dispose);
  addTearDown(profiles.dispose);
  return pumpApp(
    tester,
    path: path,
    authRepository: auth,
    profileRepository: profiles,
  );
}

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, int index, String value) async {
  final field = find.byType(DropdownButtonFormField<String>).at(index);
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

/// Picks a host university in the searchable Add exchange field.
Future<void> chooseUniversity(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select university'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Real detail route receives ID; missing post recovers; new is not an ID',
    (tester) async {
      final router = await open(tester, '/posts/post1');
      expect(find.byType(PostDetailScreen), findsOneWidget);
      expect(find.text('Great courses, hard housing'), findsOneWidget);
      router.go('/posts/no-such-post');
      await tester.pumpAndSettle();
      expect(find.text('This post is not available.'), findsOneWidget);
      router.go('/posts/new?universityId=tu-delft');
      await tester.pumpAndSettle();
      expect(find.byType(NewPostScreen), findsOneWidget);
      expect(find.text('TU Delft'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );
  testWidgets(
    'Comments reject whitespace and report dialog fits a narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final posts = FakePostRepository(placeholderPosts);
      final before = postById('post1')!.comments.length;
      await pumpApp(tester, path: '/posts/post1', postRepository: posts);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(posts.posts.first.comments.length, before);
      await tester.enterText(find.byType(TextField), 'Useful information');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      final added = posts.posts.first.comments.last;
      expect(added.text, 'Useful information');
      expect(added.authorId, 'test-user');
      // On this small screen the list is long, so scroll to each part.
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Useful information'),
        200,
        scrollable: list,
      );
      expect(find.text('Useful information'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Comments (${before + 1})'),
        -200,
        scrollable: list,
      );
      expect(find.text('Comments (${before + 1})'), findsOneWidget);
      // The shared placeholder post itself is left untouched.
      expect(postById('post1')!.comments.length, before);
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Report');
      expect(find.text('Report this post?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapText(tester, 'Spam');
      await tapText(tester, 'Report');
      expect(
        find.text('Thanks. Moderators will review this post.'),
        findsOneWidget,
      );
      expect(posts.reports.single, (
        postId: 'post1',
        reporterId: 'test-user',
        reason: 'Spam',
        comment: null,
      ));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Report shows an error when saving fails', (tester) async {
    final posts = FakePostRepository(placeholderPosts);
    await pumpApp(tester, path: '/posts/post1', postRepository: posts);
    posts.actionError = Exception('denied');
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Report');
    await tapText(tester, 'Inaccurate');
    await tapText(tester, 'Report');
    expect(
      find.text('Could not send your report. Please try again.'),
      findsOneWidget,
    );
    expect(posts.reports, isEmpty);
  });

  testWidgets(
    'Adding then editing exchange updates profile once and preserves status',
    (tester) async {
      final profiles = FakeProfileRepository();
      final router = await openSignedIn(tester, '/profile/edit', profiles);
      final originalCount = profiles.current!.experiences.length;
      await tapText(tester, 'Add exchange');
      expect(find.byType(AddExchangeScreen), findsOneWidget);
      await tapText(tester, 'Save exchange');
      expect(find.text('Please select a university.'), findsOneWidget);
      expect(find.text('Choose Going or Returned.'), findsOneWidget);
      expect(profiles.current!.experiences.length, originalCount);
      await chooseUniversity(tester, 'Lund University');
      await choose(tester, 0, 'Spring 2027');
      await tapText(tester, 'Going');
      await tapText(tester, 'Save exchange');
      await tapText(tester, 'OK');
      expect(router.state.uri.path, '/profile/edit');
      expect(profiles.current!.experiences.length, originalCount + 1);
      final added = profiles.current!.experiences.last;
      expect(added.status, ExchangeStatus.planning);
      expect(find.text('Lund University · Spring 2027'), findsOneWidget);
      final edit = find.byTooltip('Edit experience').last;
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Edit exchange'), findsOneWidget);
      await tapText(tester, 'Returned');
      await tapText(tester, 'Save exchange');
      await tapText(tester, 'OK');
      expect(profiles.current!.experiences.length, originalCount + 1);
      expect(profiles.current!.experiences.last.id, added.id);
      expect(
        profiles.current!.experiences.last.status,
        ExchangeStatus.returned,
      );
    },
  );
  testWidgets('Direct exchange URL saves data and returns to Edit profile', (
    tester,
  ) async {
    final profiles = FakeProfileRepository();
    final router = await openSignedIn(
      tester,
      '/profile/exchanges/new',
      profiles,
    );
    final count = profiles.current!.experiences.length;
    await chooseUniversity(tester, 'TU Delft');
    await choose(tester, 0, 'Fall 2026');
    await tapText(tester, 'Going');
    await tapText(tester, 'Save exchange');
    await tapText(tester, 'OK');
    expect(router.state.uri.path, '/profile/edit');
    expect(profiles.current!.experiences.length, count + 1);
    await tapText(tester, 'Save changes');
    await tapText(tester, 'OK');
    expect(router.state.uri.path, '/profile');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Post detail shows an error and loads again on retry', (
    tester,
  ) async {
    final posts = FakePostRepository(placeholderPosts)
      ..watchError = Exception('offline');
    await pumpApp(tester, path: '/posts/post1', postRepository: posts);
    expect(find.text('Could not load this post'), findsOneWidget);
    posts.watchError = null;
    await tapText(tester, 'Try again');
    expect(find.text('Great courses, hard housing'), findsOneWidget);
  });

  testWidgets('Post detail keeps the comment when sending fails', (
    tester,
  ) async {
    final posts = FakePostRepository(placeholderPosts)
      ..actionError = Exception('denied');
    await pumpApp(tester, path: '/posts/post1', postRepository: posts);
    await tester.enterText(find.byType(TextField), 'Is housing hard?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not send your comment. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Is housing hard?'), findsOneWidget);
  });

  testWidgets(
    'New post requires all ratings and saves through the repository',
    (tester) async {
      final posts = FakePostRepository();
      final router = await pumpApp(
        tester,
        path: '/posts/new?universityId=tu-delft',
        postRepository: posts,
      );
      await tapText(tester, 'Publish');
      expect(find.text('Give 1 to 5 stars.'), findsNWidgets(6));
      expect(posts.posts, isEmpty);
      await fillNewPost(tester);
      await tapText(tester, 'Publish');
      expect(find.text('Post published on the TU Delft page.'), findsOneWidget);
      expect(find.text('Post published'), findsOneWidget);
      await tapText(tester, 'OK');
      expect(router.state.uri.path, '/universities/tu-delft');
      final saved = posts.posts.single;
      expect(saved.authorId, 'test-user');
      expect(saved.universityId, 'tu-delft');
      expect(saved.courses, ['Algorithms', 'Databases']);
      expect(saved.ratingFor(RatingCategory.housing), 4);
    },
  );

  testWidgets('Publishing offline says the post will be sent later', (
    tester,
  ) async {
    final posts = FakePostRepository();
    await pumpApp(
      tester,
      path: '/posts/new?universityId=tu-delft',
      postRepository: posts,
      connectivityService: FakeConnectivityService(online: false),
    );
    await fillNewPost(tester);
    await tapText(tester, 'Publish');
    expect(find.text('Post saved'), findsOneWidget);
    expect(find.textContaining('after you are back online'), findsOneWidget);
    expect(find.textContaining('now visible'), findsNothing);
    expect(posts.posts, hasLength(1));
  });

  testWidgets('New post shows an error and stays open when saving fails', (
    tester,
  ) async {
    final router = await pumpApp(
      tester,
      path: '/posts/new?universityId=tu-delft',
      postRepository: FakePostRepository()..actionError = Exception('denied'),
    );
    await fillNewPost(tester);
    await tapText(tester, 'Publish');
    expect(
      find.text('Could not publish your post. Please try again.'),
      findsOneWidget,
    );
    expect(router.state.uri.path, '/posts/new');
    expect(find.text('Publish'), findsOneWidget);
  });

  // The test user's home is Sabancı University (not in the list), they are
  // going to TU Delft and came back from Uppsala University.
  group('Post permission', () {
    testWidgets('New post opens the form for an allowed university', (
      tester,
    ) async {
      await openSignedIn(
        tester,
        '/posts/new?universityId=uppsala',
        FakeProfileRepository(),
      );
      expect(find.text('Uppsala University'), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);
      expect(find.text(kPostNotAllowedMessage), findsNothing);
    });

    testWidgets(
      'New post shows the reason and no form for another university',
      (tester) async {
        await openSignedIn(
          tester,
          '/posts/new?universityId=vienna',
          FakeProfileRepository(),
        );
        expect(find.text(kPostNotAllowedMessage), findsOneWidget);
        expect(find.byType(Form), findsNothing);
        expect(find.text('Publish'), findsNothing);
      },
    );

    testWidgets('New post dropdown lists only the allowed universities', (
      tester,
    ) async {
      await openSignedIn(tester, '/posts/new', FakeProfileRepository());
      final field = find.byType(DropdownButtonFormField<String>).first;
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(find.text('TU Delft'), findsWidgets);
      expect(find.text('Uppsala University'), findsWidgets);
      expect(find.text('University of Vienna'), findsNothing);
      expect(find.text('Politecnico di Milano'), findsNothing);
      expect(find.text('KU Leuven'), findsNothing);
    });

    testWidgets('New post shows the reason when no university is allowed', (
      tester,
    ) async {
      await openSignedIn(
        tester,
        '/posts/new',
        FakeProfileRepository(
          profile: kCurrentUser.copyWith(experiences: const []),
        ),
      );
      expect(find.text(kPostNotAllowedMessage), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
    });

    testWidgets('University page hides Write post when it is not allowed', (
      tester,
    ) async {
      final router = await openSignedIn(
        tester,
        '/universities/vienna',
        FakeProfileRepository(),
      );
      expect(find.text('Write post'), findsNothing);
      // The reason sits under the ratings, below the first screen.
      await tester.scrollUntilVisible(
        find.text(kPostNotAllowedMessage),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(kPostNotAllowedMessage), findsOneWidget);
      router.go('/universities/tu-delft');
      await tester.pumpAndSettle();
      expect(find.text('Write post'), findsOneWidget);
      expect(find.text(kPostNotAllowedMessage), findsNothing);
    });
  });
}

/// Fills every required New post field with valid values.
Future<void> fillNewPost(WidgetTester tester) async {
  await choose(tester, 1, 'Fall 2025');
  final courses = find.byType(TextFormField).first;
  await tester.ensureVisible(courses);
  await tester.enterText(courses, 'Algorithms, Databases');
  for (var i = 0; i < 6; i++) {
    final star = find.byTooltip('Rate 4 of 5 stars').at(i);
    await tester.ensureVisible(star);
    await tester.tap(star);
    await tester.pump();
  }
}
