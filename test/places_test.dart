import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/providers/places_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_backend.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_preferences.dart';
import 'support/pump_app.dart';

void main() {
  void largePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Cities are sorted, so tests start on Delft through the saved filter,
  /// the same way the app restores the last city.
  FakePreferencesService delft() =>
      FakePreferencesService()..placesCity = 'Delft';

  Future<void> pickFromDropdown<T>(
    WidgetTester tester,
    Finder dropdown,
    String option,
  ) async {
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  testWidgets('Places reads the repository and filters by city and category', (
    tester,
  ) async {
    largePhone(tester);
    await pumpApp(tester, path: '/places', preferencesService: delft());
    expect(find.text('Dok Coffee'), findsOneWidget);
    expect(find.text('Café · Delft'), findsWidgets);
    // One review per seed place, so the rating is a whole number.
    expect(find.text('5 · 1 review'), findsWidgets);
    expect(find.textContaining('4.5'), findsNothing);
    expect(find.text('Café Linné'), findsNothing);
    // Students add no photos: the card shows the category icon.
    expect(find.byIcon(Icons.local_cafe_outlined), findsWidgets);
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
      findsNothing,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Sights'));
    await tester.pumpAndSettle();
    expect(find.text('Oude Kerk'), findsOneWidget);
    expect(find.text('Dok Coffee'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Nightlife'));
    await tester.pumpAndSettle();
    expect(find.text('Kofi'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    expect(find.text('Café Linné'), findsOneWidget);
    expect(find.text('Dok Coffee'), findsNothing);

    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Lund',
    );
    expect(find.text('No places rated in Lund yet.'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Add place'), findsOneWidget);
  });

  testWidgets('Only the owner sees delete; deleting asks first', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );

    // demo-p1 (Dok Coffee) belongs to the test user, the others do not.
    expect(find.byTooltip('Remove Dok Coffee'), findsOneWidget);
    expect(find.byTooltip('Remove Oude Kerk'), findsNothing);

    await tester.tap(find.byTooltip('Remove Dok Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Delete place?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Dok Coffee'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Dok Coffee'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Dok Coffee'), findsNothing);
    expect(find.text('Dok Coffee deleted'), findsOneWidget);
    expect(repository.places.any((p) => p.id == 'demo-p1'), isFalse);
  });

  testWidgets('A failed delete shows an error SnackBar', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed()
      ..actionError = Exception('offline');
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.byTooltip('Remove Dok Coffee'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not delete Dok Coffee. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Dok Coffee'), findsOneWidget);
  });

  testWidgets('Places shows loading, then an error with retry', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed()..neverEmit = true;
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
      settle: false,
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Loading places…'), findsOneWidget);

    repository
      ..neverEmit = false
      ..watchError = Exception('permission-denied');
    final provider = Provider.of<PlacesProvider>(
      tester.element(find.text('Loading places…')),
      listen: false,
    );
    provider.retry();
    await tester.pumpAndSettle();
    expect(find.text('Could not load places'), findsOneWidget);

    repository.watchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Dok Coffee'), findsOneWidget);
  });

  testWidgets('City and category are restored from saved preferences', (
    tester,
  ) async {
    largePhone(tester);
    final preferences = FakePreferencesService()
      ..placesCity = 'Uppsala'
      ..placesCategory = 'sights';
    await pumpApp(tester, path: '/places', preferencesService: preferences);
    expect(find.text('Uppsala Cathedral'), findsOneWidget);
    expect(find.text('Café Linné'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Café'));
    await tester.pumpAndSettle();
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Delft',
    );
    expect(preferences.placesCity, 'Delft');
    expect(preferences.placesCategory, 'cafe');
  });

  testWidgets('Add place shows inline errors, saves, then shows a dialog', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    final router = await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.text('Add place'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/places/new');

    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Place name is required.'), findsOneWidget);
    expect(find.text('Choose a city.'), findsOneWidget);
    expect(find.text('Choose a category.'), findsOneWidget);
    expect(find.text('Give 1 to 5 stars.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, 'Fika Corner');
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    await pickFromDropdown<PlaceCategory>(
      tester,
      find.byType(DropdownButtonFormField<PlaceCategory>),
      'Café',
    );
    await tester.ensureVisible(find.byTooltip('Rate 4 of 5 stars'));
    await tester.tap(find.byTooltip('Rate 4 of 5 stars'));
    await tester.enterText(find.byType(TextFormField).at(1), 'Cinnamon buns');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Place added'), findsOneWidget);
    expect(
      find.text('Thanks! Your rating is now on the Uppsala list.'),
      findsOneWidget,
    );
    final saved = repository.places.first;
    expect(saved.name, 'Fika Corner');
    expect(saved.comment, 'Cinnamon buns');
    expect(saved.rating, 4);
    expect(saved.ownerId, 'test-user');

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/places');
    expect(find.text('Fika Corner'), findsOneWidget);
    expect(find.text('Café · Uppsala'), findsWidgets);
    // The new place is the user's own, so it can be deleted.
    expect(find.byTooltip('Remove Fika Corner'), findsOneWidget);
  });

  testWidgets('Add place keeps the form and shows an error if saving fails', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed()
      ..actionError = Exception('offline');
    await pumpApp(tester, path: '/places/new', placeRepository: repository);
    await tester.enterText(find.byType(TextFormField).first, 'Fika Corner');
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    await pickFromDropdown<PlaceCategory>(
      tester,
      find.byType(DropdownButtonFormField<PlaceCategory>),
      'Café',
    );
    await tester.ensureVisible(find.byTooltip('Rate 3 of 5 stars'));
    await tester.tap(find.byTooltip('Rate 3 of 5 stars'));
    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save the place. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Place added'), findsNothing);
    expect(find.text('Fika Corner'), findsOneWidget);
  });

  testWidgets('Add place limits the name to 100 characters', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    final before = repository.places.length;
    await pumpApp(tester, path: '/places/new', placeRepository: repository);
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'P' * 101);
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    await pickFromDropdown<PlaceCategory>(
      tester,
      find.byType(DropdownButtonFormField<PlaceCategory>),
      'Café',
    );
    await tester.ensureVisible(find.byTooltip('Rate 3 of 5 stars'));
    await tester.tap(find.byTooltip('Rate 3 of 5 stars'));
    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsOneWidget);
    expect(repository.places, hasLength(before));

    // Spaces around the name are not saved, so they do not count.
    await tester.enterText(name, '  ${'P' * 100}  ');
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsNothing);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.places.first.name, 'P' * 100);
  });

  testWidgets('Edit place limits the name to 100 characters', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.byTooltip('Edit Dok Coffee'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'P' * 101);
    final save = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsOneWidget);
    expect(repository.places.any((p) => p.name == 'Dok Coffee'), isTrue);
  });

  testWidgets('The owner edits a place and adds a Google Maps link', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    // Only the test user's own place (Dok Coffee) can be edited.
    expect(find.byTooltip('Edit Oude Kerk'), findsNothing);
    await tester.tap(find.byTooltip('Edit Dok Coffee'));
    await tester.pumpAndSettle();

    expect(find.text('Edit place'), findsOneWidget);
    final fields = find.byType(TextFormField);
    expect(
      tester.widget<TextFormField>(fields.first).controller!.text,
      'Dok Coffee',
    );

    // Rating and comment are changed through the review, not here.
    expect(find.text('Your rating'), findsNothing);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.first, 'Dok Coffee Bar');
    await tester.enterText(fields.at(1), 'https://maps.app.goo.gl/dok123');
    final save = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Edit place'), findsNothing);
    expect(find.text('Changes saved'), findsOneWidget);
    expect(find.text('Dok Coffee Bar'), findsOneWidget);
    final saved = repository.places.firstWhere((p) => p.id == 'demo-p1');
    expect(saved.name, 'Dok Coffee Bar');
    expect(saved.mapsUrl, 'https://maps.app.goo.gl/dok123');
    expect(saved.ownerId, 'test-user');
    expect(saved.city, 'Delft');
    expect(saved.ratingCount, 1);
    expect(saved.ratingTotal, 5);
  });

  testWidgets('A failed edit keeps the form open with an error', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.byTooltip('Edit Dok Coffee'));
    await tester.pumpAndSettle();
    repository.actionError = Exception('offline');
    final save = find.widgetWithText(FilledButton, 'Save changes');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save your changes. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Edit place'), findsOneWidget);
  });

  testWidgets('Open in Google Maps hands the link to the launcher', (
    tester,
  ) async {
    largePhone(tester);
    final launcher = FakeLinkLauncher();
    await pumpApp(
      tester,
      path: '/places',
      preferencesService: delft(),
      linkLauncher: launcher,
    );
    // The seed gives Dok Coffee and Oude Kerk a Maps link, the rest none.
    expect(find.text('Open in Google Maps'), findsNWidgets(2));
    await tester.tap(find.text('Open in Google Maps').first);
    await tester.pumpAndSettle();
    expect(launcher.opened, hasLength(1));
    expect(launcher.opened.single.host, 'www.google.com');
  });

  testWidgets('A Maps link that cannot open shows an error', (tester) async {
    largePhone(tester);
    await pumpApp(
      tester,
      path: '/places',
      preferencesService: delft(),
      linkLauncher: FakeLinkLauncher(result: false),
    );
    await tester.tap(find.text('Open in Google Maps').first);
    await tester.pumpAndSettle();
    expect(find.text('Could not open Google Maps.'), findsOneWidget);
  });

  testWidgets('Add place checks and saves the optional links', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(tester, path: '/places/new', placeRepository: repository);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Fika Corner');
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    await pickFromDropdown<PlaceCategory>(
      tester,
      find.byType(DropdownButtonFormField<PlaceCategory>),
      'Café',
    );
    await tester.ensureVisible(find.byTooltip('Rate 5 of 5 stars'));
    await tester.tap(find.byTooltip('Rate 5 of 5 stars'));
    // No photo field: students do not add pictures.
    expect(find.text('Photo link (optional)'), findsNothing);
    await tester.enterText(fields.at(2), 'https://bing.com/maps/fika');
    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Use a Google Maps link (google.com/maps or maps.app.goo.gl).'),
      findsOneWidget,
    );
    expect(find.text('Place added'), findsNothing);

    await tester.enterText(fields.at(2), 'https://maps.app.goo.gl/fika1');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Place added'), findsOneWidget);
    final saved = repository.places.first;
    expect(saved.mapsUrl, 'https://maps.app.goo.gl/fika1');
  });

  testWidgets('A new place starts with the creator\'s review', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(tester, path: '/places/new', placeRepository: repository);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Fika Corner');
    await pickFromDropdown<String>(
      tester,
      find.byType(DropdownButtonFormField<String>),
      'Uppsala',
    );
    await pickFromDropdown<PlaceCategory>(
      tester,
      find.byType(DropdownButtonFormField<PlaceCategory>),
      'Café',
    );
    await tester.ensureVisible(find.byTooltip('Rate 4 of 5 stars'));
    await tester.tap(find.byTooltip('Rate 4 of 5 stars'));
    await tester.enterText(fields.at(1), 'Cinnamon buns');
    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = repository.places.first;
    expect(saved.ratingCount, 1);
    expect(saved.ratingTotal, 4);
    final review = repository.reviews[saved.id]!.single;
    expect(review.uid, 'test-user');
    expect(review.rating, 4);
    expect(review.comment, 'Cinnamon buns');
  });

  testWidgets('The card shows at most two lines of the comment', (
    tester,
  ) async {
    largePhone(tester);
    final long = List.filled(40, 'really good coffee').join(' ');
    final repository = FakePlaceRepository.withSeed();
    await repository.saveReview(
      'demo-p1',
      PlaceReview(uid: 'test-user', rating: 5, authorName: 'Me', comment: long),
    );
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    final comment = tester.widget<Text>(find.text('“$long”'));
    expect(comment.maxLines, 2);
    expect(comment.overflow, TextOverflow.ellipsis);
  });

  testWidgets('Anyone can rate an existing place; the average updates', (
    tester,
  ) async {
    largePhone(tester);
    final long = List.filled(20, 'lovely old church').join(' ');
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    final before = repository.places.length;
    // Oude Kerk was added by someone else.
    expect(find.byTooltip('Edit Oude Kerk'), findsNothing);
    await tester.tap(find.text('Oude Kerk'));
    await tester.pumpAndSettle();

    expect(find.text('Reviews (1)'), findsOneWidget);
    expect(find.text('Added by Rümeysa Ş.'), findsOneWidget);
    await tester.tap(find.text('Rate this place'));
    await tester.pumpAndSettle();
    // Saving without stars asks for a rating.
    await tester.tap(find.text('Save review'));
    await tester.pump();
    expect(find.text('Give 1 to 5 stars.'), findsOneWidget);
    await tester.tap(find.byTooltip('Rate 3 of 5 stars').last);
    await tester.enterText(find.byType(TextField).last, long);
    await tester.tap(find.text('Save review'));
    await tester.pumpAndSettle();

    expect(find.text('Thanks! Your review was added'), findsOneWidget);
    expect(find.text('Reviews (2)'), findsOneWidget);
    // (5 + 3) / 2: an average of several reviews has one decimal.
    expect(find.text('4.0 · 2 reviews'), findsOneWidget);
    // The full comment is shown on the detail screen.
    expect(tester.widget<Text>(find.text(long)).maxLines, isNull);
    expect(find.text('You'), findsOneWidget);
    expect(repository.places, hasLength(before));
    final place = repository.places.firstWhere((p) => p.id == 'demo-p3');
    expect(place.ratingCount, 2);
    expect(place.ratingTotal, 8);

    // Changing the review replaces it instead of adding another one.
    await tester.tap(find.text('Edit your review'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rate 4 of 5 stars').last);
    await tester.tap(find.text('Save review'));
    await tester.pumpAndSettle();
    expect(find.text('4.5 · 2 reviews'), findsOneWidget);
    expect(repository.reviews['demo-p3'], hasLength(2));

    await tester.tap(find.text('Edit your review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete my review'));
    await tester.pumpAndSettle();
    expect(find.text('Your review was removed'), findsOneWidget);
    expect(find.text('5 · 1 review'), findsOneWidget);
    expect(find.text('Rate this place'), findsOneWidget);

    // Back on the list the card shows the same average.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Oude Kerk'), findsOneWidget);
  });

  testWidgets('A review that cannot be saved shows an error', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.text('Kantine Oost'));
    await tester.pumpAndSettle();
    repository.actionError = Exception('offline');
    await tester.tap(find.text('Rate this place'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rate 5 of 5 stars').last);
    await tester.tap(find.text('Save review'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save your review. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Reviews (1)'), findsOneWidget);
  });

  testWidgets('Top rated sorts within the chosen category', (tester) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed();
    // Dok Coffee: (5 + 1) / 2 = 3.0, below Café Kobus Kuch with 4.
    await repository.saveReview(
      'demo-p1',
      const PlaceReview(uid: 'utku', rating: 1, authorName: 'Utku'),
    );
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Café'));
    await tester.pumpAndSettle();
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    // Newest first keeps the repository order.
    expect(top('Dok Coffee'), lessThan(top('Café Kobus Kuch')));

    await tester.tap(find.text('Top rated'));
    await tester.pumpAndSettle();
    expect(top('Café Kobus Kuch'), lessThan(top('Dok Coffee')));
    expect(find.text('Oude Kerk'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    // 5 > 4 > 4 (ties stay newest first) > 3 with 2 reviews > 3 with 1.
    final provider = Provider.of<PlacesProvider>(
      tester.element(find.text('Oude Kerk')),
      listen: false,
    );
    expect(provider.visiblePlaces.map((p) => p.name), [
      'Oude Kerk',
      'Kantine Oost',
      'Café Kobus Kuch',
      'Dok Coffee',
      'Kofi',
    ]);
  });

  testWidgets('An old place shows its creator\'s rating as their review', (
    tester,
  ) async {
    largePhone(tester);
    // Saved before reviews: the rating and comment are on the place itself.
    final repository = FakePlaceRepository([
      const Place(
        id: 'old',
        name: 'Locus Publicus',
        city: 'Delft',
        category: PlaceCategory.nightlife,
        ratingCount: 1,
        ratingTotal: 4,
        legacyRating: 4,
        addedBy: 'Rümeysa Ş.',
        ownerId: 'test-user',
        comment: 'had lots of fun',
      ),
    ]);
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
    );
    await tester.tap(find.text('Locus Publicus'));
    await tester.pumpAndSettle();
    expect(find.text('No reviews yet. Be the first!'), findsNothing);
    expect(find.text('Reviews (1)'), findsOneWidget);
    expect(find.text('had lots of fun'), findsOneWidget);
    expect(find.text('You · added this place'), findsOneWidget);

    // The creator edits it; saving turns it into a real review.
    await tester.tap(find.text('Edit your review'));
    await tester.pumpAndSettle();
    expect(find.text('Delete my review'), findsNothing);
    expect(find.text('had lots of fun'), findsWidgets);
    await tester.tap(find.byTooltip('Rate 5 of 5 stars').last);
    await tester.tap(find.text('Save review'));
    await tester.pumpAndSettle();
    expect(find.text('Your review was updated'), findsOneWidget);
    expect(find.text('Reviews (1)'), findsOneWidget);
    expect(find.text('5 · 1 review'), findsOneWidget);
    final place = repository.places.single;
    expect(place.legacyRating, 0);
    expect(place.ratingCount, 1);
    expect(place.ratingTotal, 5);
    expect(repository.reviews['old']!.single.comment, 'had lots of fun');
  });

  testWidgets('Edit place says where to change the rating and comment', (
    tester,
  ) async {
    largePhone(tester);
    await pumpApp(tester, path: '/places', preferencesService: delft());
    await tester.tap(find.byTooltip('Edit Dok Coffee'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'To change your rating or comment, open the place and tap '
        '"Edit your review".',
      ),
      findsOneWidget,
    );
  });

  test(
    'PlacesProvider only accepts whole-number ratings from 1 to 5',
    () async {
      final repository = FakePlaceRepository.withSeed();
      final provider = PlacesProvider(repository, FakePreferencesService());
      addTearDown(provider.dispose);
      await provider.ready;
      provider.bindUser('someone');
      final place = repository.places.first;
      await expectLater(
        provider.saveReview(place, rating: 0, authorName: 'A'),
        throwsArgumentError,
      );
      await expectLater(
        provider.saveReview(place, rating: 6, authorName: 'A'),
        throwsArgumentError,
      );
      await provider.saveReview(place, rating: 2, authorName: '  ');
      final review = repository.reviews[place.id]!.first;
      expect(review.uid, 'someone');
      expect(review.authorName, 'Student');
      expect(repository.places.first.ratingCount, 2);
    },
  );
}
