import 'dart:async';

import 'package:erasmus_hub/features/home/add_university_screen.dart';
import 'package:erasmus_hub/features/home/home_screen.dart';
import 'package:erasmus_hub/features/home/university_detail_screen.dart';
import 'package:erasmus_hub/features/home/widgets/university_card.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/services/repositories/post_repository.dart';
import 'package:erasmus_hub/services/repositories/university_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fake_post_repository.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

/// Test data owned by these tests, so they do not depend on placeholder data.
const _universities = [
  University(
    id: 'tu-delft',
    name: 'TU Delft',
    city: 'Delft',
    country: 'Netherlands',
  ),
  University(
    id: 'uppsala',
    name: 'Uppsala University',
    city: 'Uppsala',
    country: 'Sweden',
  ),
  University(
    id: 'lund',
    name: 'Lund University',
    city: 'Lund',
    country: 'Sweden',
  ),
  University(
    id: 'ku-leuven',
    name: 'KU Leuven',
    city: 'Leuven',
    country: 'Belgium',
  ),
  University(
    id: 'vienna',
    name: 'University of Vienna',
    city: 'Vienna',
    country: 'Austria',
  ),
];

List<Post> _posts() => [
  fakePost(
    'post1',
    'tu-delft',
    title: 'Great courses, hard housing',
    ratings: {RatingCategory.housing: 2, RatingCategory.professors: 5},
  ),
  fakePost('post2', 'uppsala', title: 'Cold but lovely'),
];

/// Mehmet's screens with a small local router, so the tests do not depend
/// on how the shared app router is wired. Every call gets fresh fake
/// repositories unless a test passes its own.
Future<GoRouter> openScreens(
  WidgetTester tester,
  String path, {
  UniversityRepository? repository,
  PostRepository? posts,
  bool settle = true,
}) async {
  final router = GoRouter(
    initialLocation: path,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'universities/:id',
            builder: (context, state) => UniversityDetailScreen(
              universityId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/add-university',
        builder: (context, state) => const AddUniversityScreen(),
      ),
      GoRoute(
        path: '/posts/new',
        builder: (context, state) => const Scaffold(body: Text('New post')),
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (context, state) => const Scaffold(body: Text('Post page')),
      ),
      GoRoute(
        path: '/places',
        builder: (context, state) => const Scaffold(body: Text('Places page')),
      ),
    ],
  );
  return pumpApp(
    tester,
    router: router,
    path: path,
    universityRepository: repository ?? FakeUniversityRepository(_universities),
    postRepository: posts ?? FakePostRepository(_posts()),
    settle: settle,
  );
}

/// Opens the Country sheet and picks [country], scrolling the list to it.
Future<void> pickCountry(WidgetTester tester, String country) async {
  await tester.tap(find.text('Country'));
  await tester.pumpAndSettle();
  final sheet = find.byType(BottomSheet);
  final option = find.descendant(of: sheet, matching: find.text(country));
  await tester.scrollUntilVisible(
    option,
    100,
    scrollable: find
        .descendant(of: sheet, matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

/// What Firestore reports without a connection.
final _offline = FirebaseException(
  plugin: 'cloud_firestore',
  code: 'unavailable',
);

/// Like Firestore: the post list never contains comments, they are counted
/// separately.
class _CountingPostRepository extends FakePostRepository {
  _CountingPostRepository(super.initial, this.counts);

  final Map<String, int> counts;
  Object? countError;

  @override
  Future<int> countComments(String postId) async {
    final error = countError;
    if (error != null) throw error;
    return counts[postId] ?? 0;
  }
}

void main() {
  testWidgets('Home lists universities and search narrows the list', (
    tester,
  ) async {
    await openScreens(tester, '/');
    expect(find.text('Find your destination'), findsOneWidget);
    expect(find.byType(UniversityCard), findsWidgets);
    // Search matches the start of the name, ignoring case.
    await tester.enterText(find.byType(TextField), 'tu D');
    await tester.pumpAndSettle();
    expect(find.byType(UniversityCard), findsOneWidget);
    expect(find.text('TU Delft'), findsOneWidget);
  });

  testWidgets('Search and country filter are sent to the repository together', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    await openScreens(tester, '/', repository: repository);
    await pickCountry(tester, 'Sweden');
    await tester.enterText(find.byType(TextField), 'Upp');
    await tester.pumpAndSettle();

    expect(repository.watchCalls.last, (prefix: 'Upp', country: 'Sweden'));
    expect(find.byType(UniversityCard), findsOneWidget);
    expect(find.text('Uppsala University'), findsOneWidget);

    // Clearing the search keeps the country filter.
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(repository.watchCalls.last, (prefix: '', country: 'Sweden'));
    expect(find.byType(UniversityCard), findsNWidgets(2));
  });

  testWidgets('Home shows a loading state until universities arrive', (
    tester,
  ) async {
    await openScreens(
      tester,
      '/',
      repository: FakeUniversityRepository(_universities)..hold = true,
      settle: false,
    );
    await tester.pump();
    expect(find.text('Loading universities…'), findsOneWidget);
    expect(find.byType(UniversityCard), findsNothing);
  });

  testWidgets('Home shows an error state and retries', (tester) async {
    final repository = FakeUniversityRepository(_universities)
      ..watchError = Exception('offline');
    await openScreens(tester, '/', repository: repository);
    expect(find.text('Could not load universities'), findsOneWidget);
    expect(find.byType(UniversityCard), findsNothing);

    repository.watchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load universities'), findsNothing);
    expect(find.byType(UniversityCard), findsWidgets);
  });

  testWidgets('Home keeps the loaded list when the connection is lost', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    final posts = FakePostRepository(_posts());
    await openScreens(tester, '/', repository: repository, posts: posts);
    expect(find.text('KU Leuven'), findsOneWidget);
    expect(find.text('3.5 · 1 post'), findsOneWidget);

    repository.failWatchers(_offline);
    posts.failWatchers(_offline);
    await tester.pumpAndSettle();
    expect(find.text('KU Leuven'), findsOneWidget);
    expect(find.text('3.5 · 1 post'), findsOneWidget);
    expect(find.text('Could not load universities'), findsNothing);
    expect(find.textContaining('Could not refresh.'), findsOneWidget);

    // Search still works on the loaded list, and clearing it restores it.
    await tester.enterText(find.byType(TextField), 'upp');
    await tester.pumpAndSettle();
    expect(find.byType(UniversityCard), findsOneWidget);
    expect(find.text('Uppsala University'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('KU Leuven'), findsOneWidget);

    repository.watchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not refresh.'), findsNothing);
    expect(find.text('KU Leuven'), findsOneWidget);
  });

  testWidgets('Home shows an empty state when there are no universities', (
    tester,
  ) async {
    await openScreens(tester, '/', repository: FakeUniversityRepository());
    expect(find.text('No universities found'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Add university'),
      findsOneWidget,
    );
  });

  testWidgets('Home lists universities ordered by name', (tester) async {
    await openScreens(
      tester,
      '/',
      repository: FakeUniversityRepository(_universities),
    );
    final names = tester
        .widgetList<UniversityCard>(find.byType(UniversityCard))
        .map((card) => card.university.name)
        .toList();
    expect(names.first, 'KU Leuven');
  });

  testWidgets('Home shows empty state that opens Add university', (
    tester,
  ) async {
    final router = await openScreens(tester, '/');
    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('No results for “zzzz”'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Add university'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/add-university');
  });

  testWidgets('Country filter keeps only that country', (tester) async {
    await openScreens(tester, '/');
    await pickCountry(tester, 'Sweden');
    expect(find.byType(UniversityCard), findsNWidgets(2));
    expect(find.text('Uppsala University'), findsOneWidget);
    expect(find.text('Lund University'), findsOneWidget);
  });

  testWidgets('Tapping a card opens University detail with its posts', (
    tester,
  ) async {
    final router = await openScreens(tester, '/');
    await tester.enterText(find.byType(TextField), 'tu delft');
    await tester.pumpAndSettle();
    await tester.tap(find.text('TU Delft'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/universities/tu-delft');
    expect(find.text('Delft, Netherlands'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Great courses, hard housing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Great courses, hard housing'), findsOneWidget);
    await tester.tap(find.text('Write post'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/posts/new');
    expect(router.state.uri.queryParameters['universityId'], 'tu-delft');
  });

  testWidgets('Detail without posts shows the empty state', (tester) async {
    await openScreens(tester, '/universities/ku-leuven');
    await tester.scrollUntilVisible(
      find.textContaining('No posts yet'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('No posts yet. Be the first to share your experience.'),
      findsOneWidget,
    );
  });

  const charles = University(
    id: 'charles-university',
    name: 'Charles University',
    city: 'Prague',
    country: 'Czechia',
  );

  testWidgets('Detail shows a loading state, then the university', (
    tester,
  ) async {
    final gate = Completer<void>();
    await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles])..getGate = gate,
      posts: FakePostRepository(),
      settle: false,
    );
    await tester.pump();
    expect(find.text('Loading university…'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Charles University'), findsOneWidget);
    expect(find.text('Prague, Czechia'), findsOneWidget);
  });

  testWidgets('Detail shows an error state and retries', (tester) async {
    final repository = FakeUniversityRepository([charles])
      ..getError = Exception('offline');
    await openScreens(
      tester,
      '/universities/charles-university',
      repository: repository,
      posts: FakePostRepository(),
    );
    expect(find.text('Could not load this university'), findsOneWidget);

    repository.getError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Prague, Czechia'), findsOneWidget);
  });

  testWidgets('Detail averages the ratings of the posts from the repository', (
    tester,
  ) async {
    await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles]),
      posts: FakePostRepository([
        fakePost(
          'p1',
          'charles-university',
          title: 'Cheap and fun',
          ratings: {RatingCategory.housing: 2, RatingCategory.safety: 5},
        ),
        fakePost(
          'p2',
          'charles-university',
          title: 'Great professors',
          ratings: {RatingCategory.housing: 4},
        ),
        fakePost('p3', 'lund', title: 'Other university'),
      ]),
    );
    // Housing (2 + 4) / 2, safety 5, overall (2 + 5 + 4) / 3.
    expect(find.text('3.0'), findsOneWidget);
    expect(find.text('5.0'), findsOneWidget);
    expect(find.text('3.7'), findsOneWidget);
    expect(find.text('· 2 posts'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Great professors'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cheap and fun'), findsOneWidget);
    expect(find.text('Other university'), findsNothing);
  });

  testWidgets('Detail shows the comment counts and refreshes them', (
    tester,
  ) async {
    final posts = _CountingPostRepository(
      [
        fakePost('p1', 'charles-university', title: 'Cheap and fun'),
        fakePost('p2', 'charles-university', title: 'Great professors'),
      ],
      {'p1': 1, 'p2': 3},
    );
    final router = await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles]),
      posts: posts,
    );
    await tester.scrollUntilVisible(
      find.text('Great professors'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tester · Fall 2025 · 1 comment'), findsOneWidget);
    expect(find.text('Tester · Fall 2025 · 3 comments'), findsOneWidget);

    // A comment written on the post page is counted after coming back.
    await tester.tap(find.text('Cheap and fun'));
    await tester.pumpAndSettle();
    expect(find.text('Post page'), findsOneWidget);
    posts.counts['p1'] = 2;
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Tester · Fall 2025 · 2 comments'), findsOneWidget);
  });

  testWidgets('Detail leaves the comment count out when counting fails', (
    tester,
  ) async {
    await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles]),
      posts: _CountingPostRepository([
        fakePost('p1', 'charles-university', title: 'Cheap and fun'),
      ], {})..countError = Exception('offline'),
    );
    await tester.scrollUntilVisible(
      find.text('Cheap and fun'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tester · Fall 2025'), findsOneWidget);
    expect(find.textContaining('comment'), findsNothing);
  });

  testWidgets('Detail keeps the header when posts fail to load', (
    tester,
  ) async {
    await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles]),
      posts: FakePostRepository()..watchError = Exception('offline'),
    );
    expect(find.text('Prague, Czechia'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Could not load posts'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Could not load posts'), findsOneWidget);
  });

  testWidgets('Detail keeps the loaded posts when the connection is lost', (
    tester,
  ) async {
    final posts = FakePostRepository([
      fakePost('p1', 'charles-university', title: 'Cheap and fun'),
    ]);
    final router = await openScreens(
      tester,
      '/universities/charles-university',
      repository: FakeUniversityRepository([charles]),
      posts: posts,
    );
    final card = find.text('Cheap and fun');
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    posts.failWatchers(_offline);
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);

    // Coming back from a post reads the posts again, which fails too.
    await tester.tap(card);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    expect(find.text('Could not load posts'), findsNothing);
  });

  testWidgets('Unknown university id is recoverable', (tester) async {
    await openScreens(tester, '/universities/nowhere');
    expect(find.text('This university is not available.'), findsOneWidget);
  });

  /// Fills the Add university form; [name] goes in the first field.
  Future<void> fillAddForm(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextFormField).first, name);
    await tester.tap(find.text('Select country'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'aust');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Austria').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Graz');
  }

  final submit = find.widgetWithText(FilledButton, 'Add university');

  testWidgets('Add university validates and saves to the repository', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();

    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsNWidgets(2));
    expect(find.text('Please select a country.'), findsOneWidget);

    await fillAddForm(tester, '  University   of Graz ');
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/');
    expect(
      find.text(
        'Your university was sent for approval. Until it is approved, '
        'only you can see it.',
      ),
      findsOneWidget,
    );
    final saved = repository.universities.last;
    expect(saved.name, 'University of Graz');
    expect(saved.city, 'Graz');
    expect(saved.country, 'Austria');
    expect(saved.approved, isFalse);
    expect(saved.createdBy, 'test-user');
    // Home listens to the repository, so its creator sees the card at once.
    await tester.enterText(find.byType(TextField), 'university of g');
    await tester.pumpAndSettle();
    expect(find.text('University of Graz'), findsOneWidget);
  });

  testWidgets('Add university country search narrows the list', (tester) async {
    final repository = FakeUniversityRepository(_universities);
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select country'));
    await tester.pumpAndSettle();
    expect(find.text('Singapore'), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'singa');
    await tester.pumpAndSettle();
    expect(find.text('Singapore'), findsOneWidget);
    expect(find.text('Austria'), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No country found.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'singa');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Singapore'));
    await tester.pumpAndSettle();
    expect(find.text('Singapore'), findsOneWidget);
    expect(find.text('Select country'), findsNothing);
  });

  testWidgets('Add university rejects a duplicate name', (tester) async {
    final repository = FakeUniversityRepository(_universities);
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();

    await fillAddForm(tester, 'tu   DELFT');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/add-university');
    // Shown on the field and in a SnackBar.
    expect(
      find.text('This university is already in the list.'),
      findsNWidgets(2),
    );
    expect(repository.universities, hasLength(_universities.length));

    // Editing the name clears the field error.
    await tester.enterText(find.byType(TextFormField).first, 'TU Graz');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Form),
        matching: find.text('This university is already in the list.'),
      ),
      findsNothing,
    );
  });

  testWidgets('Pending universities of others stay hidden on Home', (
    tester,
  ) async {
    final repository = FakeUniversityRepository([
      ..._universities,
      const University(
        id: 'university-of-graz',
        name: 'University of Graz',
        city: 'Graz',
        country: 'Georgia',
        approved: false,
        createdBy: 'someone-else',
      ),
    ]);
    final router = await openScreens(tester, '/', repository: repository);
    await tester.enterText(find.byType(TextField), 'university of');
    await tester.pumpAndSettle();
    expect(find.text('University of Vienna'), findsOneWidget);
    expect(find.text('University of Graz'), findsNothing);

    // Its country must not appear in the filter either.
    await tester.tap(find.text('Country'));
    await tester.pumpAndSettle();
    expect(find.text('Austria'), findsOneWidget);
    expect(find.text('Georgia'), findsNothing);
    await tester.tap(find.text('All countries'));
    await tester.pumpAndSettle();

    router.push('/add-university');
    await tester.pumpAndSettle();
    await fillAddForm(tester, 'University of Graz');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('This university is already waiting for approval.'),
      findsNWidgets(2),
    );
  });

  testWidgets('Add university shows an error SnackBar when saving fails', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities)
      ..createError = Exception('permission-denied');
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();

    await fillAddForm(tester, 'University of Graz');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/add-university');
    expect(
      find.text('Could not add the university. Please try again.'),
      findsOneWidget,
    );
    // The button works again for a retry.
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });

  testWidgets('Add university limits the name to 100 characters', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();

    await fillAddForm(tester, 'U' * 101);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsOneWidget);
    expect(repository.universities, hasLength(_universities.length));

    // Spaces around the name are not saved, so they do not count.
    await tester.enterText(
      find.byType(TextFormField).first,
      '  ${'U' * 100}  ',
    );
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsNothing);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.universities.last.name, 'U' * 100);
  });

  testWidgets('Add university says when there is no connection', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    final router = await openScreens(tester, '/', repository: repository);
    router.push('/add-university');
    await tester.pumpAndSettle();
    await fillAddForm(tester, 'University of Graz');

    for (final error in [_offline, TimeoutException('slow')]) {
      repository.createError = error;
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.text('No connection. Try again when you are online.'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(submit)).clearSnackBars();
      await tester.pumpAndSettle();
    }

    // The form stays open and the button works again.
    repository.createError = null;
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.universities.last.name, 'University of Graz');
  });

  testWidgets('Add university clears errors while the user fixes fields', (
    tester,
  ) async {
    await openScreens(tester, '/add-university');
    await tester.tap(find.widgetWithText(FilledButton, 'Add university'));
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsNWidgets(2));

    await tester.enterText(find.byType(TextFormField).last, 'Graz');
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsOneWidget);
  });

  for (final size in [const Size(320, 568), const Size(360, 640)]) {
    for (final path in ['/', '/universities/tu-delft', '/add-university']) {
      testWidgets('$path fits $size with enlarged text', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await openScreens(tester, path);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
