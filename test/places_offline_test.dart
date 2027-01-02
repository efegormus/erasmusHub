import 'dart:async';

import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/providers/places_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_connectivity_service.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_preferences.dart';
import 'support/pump_app.dart';

/// Preferences that answer only when the test says so.
class SlowPreferences extends FakePreferencesService {
  final gate = Completer<void>();

  @override
  Future<String?> readPlacesCity() async {
    await gate.future;
    return super.readPlacesCity();
  }
}

void main() {
  final unavailable = FirebaseException(
    plugin: 'cloud_firestore',
    code: 'unavailable',
  );

  FakePreferencesService delft() =>
      FakePreferencesService()..placesCity = 'Delft';

  void largePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  PlacesProvider provider(WidgetTester tester) =>
      tester.element(find.byType(NavigationBar)).read<PlacesProvider>();

  testWidgets('The loaded list stays when the connection is lost', (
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
    expect(find.text('Dok Coffee'), findsOneWidget);
    repository.failStreams(unavailable);
    await tester.pumpAndSettle();
    expect(find.text('Dok Coffee'), findsOneWidget);
    expect(find.text('Could not load places'), findsNothing);
  });

  testWidgets('Loaded reviews stay when the connection is lost', (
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
    await tester.tap(find.text('Dok Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Reviews (1)'), findsOneWidget);
    repository.failStreams(unavailable);
    await tester.pumpAndSettle();
    expect(find.text('Reviews (1)'), findsOneWidget);
    expect(find.text('Could not load reviews'), findsNothing);
  });

  testWidgets('Offline, a city that was never opened is not called empty', (
    tester,
  ) async {
    largePhone(tester);
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: FakePlaceRepository(),
      preferencesService: delft(),
      connectivityService: FakeConnectivityService(online: false),
    );
    expect(
      find.textContaining('No places saved on this device for Delft.'),
      findsOneWidget,
    );
    expect(find.text('No places rated in Delft yet.'), findsNothing);
  });

  testWidgets('Offline, reviews that were never opened are not called empty', (
    tester,
  ) async {
    largePhone(tester);
    final repository = FakePlaceRepository.withSeed()..reviews.clear();
    await pumpApp(
      tester,
      path: '/places',
      placeRepository: repository,
      preferencesService: delft(),
      connectivityService: FakeConnectivityService(online: false),
    );
    await tester.tap(find.text('Dok Coffee'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('The reviews are not saved on this device.'),
      findsOneWidget,
    );
    expect(find.text('No reviews yet. Be the first!'), findsNothing);
  });

  testWidgets('A saved city that no longer exists falls back to the first', (
    tester,
  ) async {
    largePhone(tester);
    final preferences = FakePreferencesService()
      ..placesCity = 'Atlantis'
      ..placesCategory = 'casino';
    await pumpApp(tester, path: '/places', preferencesService: preferences);
    final places = provider(tester);
    expect(tester.takeException(), isNull);
    expect(places.city, isNot('Atlantis'));
    expect(preferences.placesCity, places.city);
    expect(places.category, isNull);
    expect(find.text('Atlantis'), findsNothing);
  });

  testWidgets('The first visit picks a city when preferences are read late', (
    tester,
  ) async {
    largePhone(tester);
    final preferences = SlowPreferences();
    await pumpApp(
      tester,
      path: '/places',
      preferencesService: preferences,
      settle: false,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Loading places…'), findsOneWidget);
    preferences.gate.complete();
    // No pumpAndSettle: the loading spinner would never settle.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(provider(tester).city, isNotNull);
    expect(find.text('Loading places…'), findsNothing);
  });

  testWidgets('A saved city that is read slowly is not replaced', (
    tester,
  ) async {
    largePhone(tester);
    final preferences = SlowPreferences()..placesCity = 'Delft';
    await pumpApp(
      tester,
      path: '/places',
      preferencesService: preferences,
      settle: false,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    preferences.gate.complete();
    await tester.pumpAndSettle();
    expect(provider(tester).city, 'Delft');
    expect(preferences.placesCity, 'Delft');
  });

  test('A first read that fails still shows the error', () async {
    final repository = FakePlaceRepository()..watchError = unavailable;
    final places = PlacesProvider(repository, delft())..bindUser('test-user');
    addTearDown(places.dispose);
    await places.ready;
    await pumpEventQueue();
    expect(places.error, unavailable);
    expect(places.places, isEmpty);
    expect(PlaceCategory.fromName('casino'), isNull);
  });
}
