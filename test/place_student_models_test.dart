import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/models/student.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Place', () {
    test('round-trips through toMap and fromMap', () {
      const place = Place(
        id: 'p1',
        name: 'Dok Coffee',
        city: 'Delft',
        category: PlaceCategory.cafe,
        ratingCount: 2,
        ratingTotal: 9,
        addedBy: 'Rümeysa Ş.',
        ownerId: 'uid-1',
        comment: 'Great flat white.',
      );
      final copy = Place.fromMap(place.toMap(), 'p1');
      expect(copy.name, 'Dok Coffee');
      expect(copy.city, 'Delft');
      expect(copy.category, PlaceCategory.cafe);
      expect(copy.rating, 4.5);
      expect(copy.ratingCount, 2);
      expect(copy.ratingTotal, 9);
      expect(copy.addedBy, 'Rümeysa Ş.');
      expect(copy.ownerId, 'uid-1');
      expect(copy.comment, 'Great flat white.');
      expect(place.toMap()['category'], 'cafe');
      // Photos and the single 'rating' field are no longer written.
      expect(place.toMap().keys, isNot(contains('imageUrl')));
      expect(place.toMap().keys, isNot(contains('rating')));
    });

    test('missing or wrong fields do not throw', () {
      final place = Place.fromMap({
        'rating': 'five',
        'category': 'museum',
        'name': 42,
      }, 'x');
      expect(place.id, 'x');
      expect(place.name, '');
      expect(place.city, '');
      expect(place.category, PlaceCategory.cafe);
      expect(place.rating, 0);
      expect(place.hasRatings, isFalse);
      expect(place.ownerId, '');
      expect(place.createdAt, isNull);
    });

    test('mapsUrl round-trips and copyWith can clear links', () {
      const place = Place(
        id: 'p1',
        name: 'Dok Coffee',
        city: 'Delft',
        category: PlaceCategory.cafe,
        ratingCount: 1,
        ratingTotal: 4,
        addedBy: 'A',
        ownerId: 'uid-1',
        mapsUrl: 'https://maps.app.goo.gl/abc',
      );
      expect(Place.fromMap(place.toMap(), 'p1').mapsUrl, place.mapsUrl);
      expect(Place.fromMap({}, 'x').mapsUrl, isNull);

      final edited = place.copyWith(name: 'Dok', mapsUrl: '');
      expect(edited.name, 'Dok');
      expect(edited.rating, 4);
      expect(edited.mapsUrl, isNull);
      expect(edited.ownerId, 'uid-1');
      expect(edited.toMap().containsKey('mapsUrl'), isFalse);
      // The edit form only sends the details, never the ratings.
      expect(edited.toDetailsMap().keys, ['name', 'city', 'category']);
    });

    test('the average comes from ratingTotal and ratingCount', () {
      final place = Place.fromMap({'ratingCount': 3, 'ratingTotal': 13}, 'a');
      expect(place.rating, closeTo(4.33, 0.01));
      expect(place.ratingLabel, '4.3');
      expect(Place.fromMap({'ratingCount': 0}, 'b').ratingLabel, '–');
      // One rater gives a whole number, so no decimals are shown.
      final one = Place.fromMap({'ratingCount': 1, 'ratingTotal': 4}, 'c');
      expect(one.ratingLabel, '4');
      // A total that cannot come from 1–5 star reviews is ignored.
      expect(
        Place.fromMap({'ratingCount': 1, 'ratingTotal': 9}, 'd').hasRatings,
        isFalse,
      );
    });

    test('an old single rating counts as one whole-number review', () {
      final place = Place.fromMap({'rating': 4.7}, 'a');
      expect(place.ratingCount, 1);
      expect(place.ratingTotal, 5);
      expect(place.ratingLabel, '5');
      expect(Place.fromMap({'rating': 9}, 'b').ratingTotal, 5);
      expect(Place.fromMap({'rating': 0}, 'c').hasRatings, isFalse);
      // It is shown as the creator's review until they save a real one.
      final old = Place.fromMap({
        'rating': 4,
        'comment': 'had lots of fun',
        'ownerId': 'uid-1',
        'addedBy': 'Rümeysa Ş.',
      }, 'd');
      expect(old.hasLegacyReview, isTrue);
      expect(old.legacyReview!.uid, 'uid-1');
      expect(old.legacyReview!.rating, 4);
      expect(old.legacyReview!.comment, 'had lots of fun');
      expect(Place.fromMap({'ratingCount': 1}, 'e').legacyReview, isNull);
    });

    test('other reviews of an old place add to its old rating', () {
      final place = Place.fromMap({
        'rating': 4,
        'ratingCount': 1,
        'ratingTotal': 2,
      }, 'a');
      expect(place.ratingCount, 2);
      expect(place.ratingTotal, 6);
      expect(place.ratingLabel, '3.0');
    });

    test('isOwnedBy only matches the owner uid', () {
      final place = Place.fromMap({'ownerId': 'uid-1'}, 'p');
      expect(place.isOwnedBy('uid-1'), isTrue);
      expect(place.isOwnedBy('uid-2'), isFalse);
      expect(place.isOwnedBy(null), isFalse);
      expect(Place.fromMap({}, 'q').isOwnedBy(''), isFalse);
    });
  });

  group('PlaceReview', () {
    test('round-trips and keeps the rating a whole number from 1 to 5', () {
      const review = PlaceReview(
        uid: 'u1',
        rating: 4,
        authorName: 'Utku',
        comment: 'Nice view',
      );
      final copy = PlaceReview.fromMap(review.toMap(), 'u1');
      expect(copy.uid, 'u1');
      expect(copy.rating, 4);
      expect(copy.authorName, 'Utku');
      expect(copy.comment, 'Nice view');
      expect(review.toMap()['rating'], isA<int>());
      expect(review.toMap()['authorId'], 'u1');
      expect(PlaceReview.fromMap({'rating': 4.6}, 'x').rating, 5);
      expect(PlaceReview.fromMap({'rating': 9}, 'x').rating, 5);
      expect(PlaceReview.fromMap({}, 'x').rating, 1);
      expect(PlaceReview.fromMap({}, 'x').authorName, 'Student');
    });
  });

  group('Documents with missing or broken fields', () {
    // Each field on its own is missing, then has a value of the wrong type.
    const broken = <Object?>[null, 'x', -3, 99, 2.5, double.nan, true, [], {}];

    test('Place never throws and keeps a possible rating', () {
      final full = <String, dynamic>{
        'name': 'Dok Coffee',
        'city': 'Delft',
        'category': 'cafe',
        'ratingCount': 2,
        'ratingTotal': 9,
        'addedBy': 'Elif',
        'ownerId': 'u1',
        'comment': 'Cosy',
        'mapsUrl': 'https://maps.app.goo.gl/x',
        'createdAt': DateTime(2026),
        'rating': 4,
      };
      expect(Place.fromMap({}, 'p').id, 'p');
      for (final key in full.keys) {
        final places = [
          Place.fromMap({...full}..remove(key), 'p'),
          for (final value in broken) Place.fromMap({...full, key: value}, 'p'),
        ];
        for (final place in places) {
          expect(place.rating, inInclusiveRange(0, 5), reason: key);
          expect(place.toMap(), isNotEmpty);
        }
      }
    });

    test('PlaceReview never throws and keeps a rating from 1 to 5', () {
      final full = <String, dynamic>{
        'rating': 4,
        'author': 'Elif',
        'comment': 'Cosy',
        'createdAt': DateTime(2026),
        'updatedAt': DateTime(2026),
      };
      for (final key in full.keys) {
        final reviews = [
          PlaceReview.fromMap({...full}..remove(key), 'u'),
          for (final value in broken)
            PlaceReview.fromMap({...full, key: value}, 'u'),
        ];
        for (final review in reviews) {
          expect(review.uid, 'u');
          expect(review.rating, inInclusiveRange(1, 5), reason: key);
          expect(review.authorName, isNotEmpty);
        }
      }
    });
  });

  group('Student', () {
    test('round-trips through toMap and fromMap', () {
      const student = Student(
        id: 's1',
        name: 'Elif K.',
        homeUniversity: 'Sabancı University',
        department: 'Computer Science',
        hostUniversity: 'TU Delft',
        term: 'Fall 2024',
        status: ExchangeStatus.returned,
        instagram: '@elif',
      );
      final copy = Student.fromMap(student.toMap(), 's1');
      expect(copy.name, 'Elif K.');
      expect(copy.hostUniversity, 'TU Delft');
      expect(copy.status, ExchangeStatus.returned);
      expect(copy.instagram, '@elif');
      expect(copy.avatarUrl, isNull);
      expect(student.toMap()['status'], 'returned');
    });

    test('missing fields fall back to empty values', () {
      final student = Student.fromMap({'status': 'unknown'}, 's2');
      expect(student.name, '');
      expect(student.department, '');
      expect(student.status, ExchangeStatus.planning);
      expect(student.hasContacts, isFalse);
    });
  });
}
