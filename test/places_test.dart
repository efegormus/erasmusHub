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
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('Café Linné'), findsNothing);
    // Thumbnails: network photos (tests return HTTP 400, so the error
    // builder shows the local logo) and the local logo when a place has
    // no photo link.
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is AssetImage),
      findsWidgets,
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

    await tester.enterText(fields.first, 'Dok Coffee Bar');
    await tester.enterText(fields.at(2), 'https://maps.app.goo.gl/dok123');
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
    await tester.enterText(fields.at(2), 'https://bing.com/maps/fika');
    await tester.enterText(fields.at(3), 'http://example.com/fika.jpg');
    final save = find.widgetWithText(FilledButton, 'Save place');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Use a Google Maps link (google.com/maps or maps.app.goo.gl).'),
      findsOneWidget,
    );
    expect(find.text('Photo link must start with https://'), findsOneWidget);
    expect(find.text('Place added'), findsNothing);

    await tester.enterText(fields.at(2), 'https://maps.app.goo.gl/fika1');
    await tester.enterText(fields.at(3), 'https://example.com/fika.jpg');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Place added'), findsOneWidget);
    final saved = repository.places.first;
    expect(saved.mapsUrl, 'https://maps.app.goo.gl/fika1');
    expect(saved.imageUrl, 'https://example.com/fika.jpg');
  });
}
