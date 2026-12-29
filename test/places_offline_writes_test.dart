import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/features/places/place_error_message.dart';
import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/services/firestore_place_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_preferences.dart';
import 'support/pump_app.dart';

const noConnection = 'No connection. Try again when you are online.';

/// Firestore without a network: every write and server read stays pending.
class _OfflineFirestore extends FakeFirestore {
  final written = <String>[];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, path);

  @override
  WriteBatch batch() => _Batch(this);

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) => Completer<T>().future;
}

// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.path);
  final _OfflineFirestore db;
  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _Document(db, '$path/${id ?? 'new-id'}');

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Completer<QuerySnapshot<Map<String, dynamic>>>().future;
}

// ignore: subtype_of_sealed_class
class _Document extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _Document(this.db, this.path);
  final _OfflineFirestore db;
  @override
  final String path;
  @override
  String get id => path.split('/').last;

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      _Collection(db, '$path/$name');

  @override
  Future<void> update(Map<Object, Object?> data) {
    db.written.add(path);
    return Completer<void>().future;
  }
}

class _Batch extends Fake implements WriteBatch {
  _Batch(this.db);
  final _OfflineFirestore db;

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) =>
      db.written.add(document.path);

  @override
  Future<void> commit() => Completer<void>().future;
}

void main() {
  const place = Place(
    id: 'p1',
    name: 'Dok Coffee',
    city: 'Delft',
    category: PlaceCategory.cafe,
    addedBy: 'Elif',
    ownerId: 'u1',
    ratingCount: 1,
    ratingTotal: 4,
  );
  const review = PlaceReview(uid: 'u1', rating: 4, authorName: 'Elif');

  group('FirestorePlaceRepository without a connection', () {
    testWidgets('adding and editing a place finish on the device', (
      tester,
    ) async {
      final db = _OfflineFirestore();
      final repository = FirestorePlaceRepository(db);
      String? id;
      var edited = false;
      unawaited(repository.createPlace(place, review).then((v) => id = v));
      unawaited(repository.updatePlace(place).then((_) => edited = true));
      await tester.pump(const Duration(seconds: 3));
      expect(id, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(id, 'new-id');
      expect(edited, isTrue);
      expect(
        db.written,
        containsAll(['places/new-id', 'places/new-id/reviews/u1', 'places/p1']),
      );
    });

    testWidgets('reviews and deletes fail instead of loading forever', (
      tester,
    ) async {
      final repository = FirestorePlaceRepository(_OfflineFirestore());
      final errors = <Object>[];
      for (final action in [
        repository.saveReview('p1', review),
        repository.deleteReview('p1', 'u1'),
        repository.deletePlace('p1'),
      ]) {
        unawaited(action.then((_) {}, onError: errors.add));
      }
      await tester.pump(const Duration(seconds: 11));
      expect(errors, hasLength(3));
      for (final error in errors) {
        expect(placeErrorMessage(error, fallback: 'other'), noConnection);
      }
    });
  });

  test('Only connection problems get the connection message', () {
    String message(Object error) => placeErrorMessage(error, fallback: 'other');
    FirebaseException firebase(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code);
    expect(message(firebase('unavailable')), noConnection);
    expect(message(firebase('network-request-failed')), noConnection);
    expect(message(TimeoutException('slow')), noConnection);
    expect(message(firebase('permission-denied')), 'other');
    expect(message(StateError('x')), 'other');
  });

  group('On screen', () {
    final unavailable = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'unavailable',
    );
    late FakePlaceRepository repository;

    Future<void> openPlaces(WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repository = FakePlaceRepository.withSeed();
      await pumpApp(
        tester,
        path: '/places',
        placeRepository: repository,
        preferencesService: FakePreferencesService()..placesCity = 'Delft',
      );
    }

    testWidgets('a review says there is no connection and can be sent again', (
      tester,
    ) async {
      await openPlaces(tester);
      await tester.tap(find.text('Kantine Oost'));
      await tester.pumpAndSettle();
      repository.actionError = unavailable;
      await tester.tap(find.text('Rate this place'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rate 5 of 5 stars').last);
      await tester.enterText(find.byType(TextField), 'Great lunch');
      await tester.tap(find.text('Save review'));
      await tester.pumpAndSettle();
      expect(find.text(noConnection), findsOneWidget);

      // Back online: the button works and the review is still filled in.
      repository.actionError = null;
      await tester.tap(find.text('Rate this place'));
      await tester.pumpAndSettle();
      expect(find.text('Great lunch'), findsOneWidget);
      await tester.tap(find.text('Save review'));
      await tester.pumpAndSettle();
      final saved = repository.reviews.values
          .expand((list) => list)
          .where((r) => r.comment == 'Great lunch');
      expect(saved.single.rating, 5);
    });

    testWidgets('deleting a place says there is no connection', (tester) async {
      await openPlaces(tester);
      final count = repository.places.length;
      repository.actionError = unavailable;
      await tester.tap(find.byTooltip('Remove Dok Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text(noConnection), findsOneWidget);
      expect(repository.places, hasLength(count));
      expect(find.byTooltip('Remove Dok Coffee'), findsOneWidget);
    });
  });
}
