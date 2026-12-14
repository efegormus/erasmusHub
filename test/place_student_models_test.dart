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
        rating: 4.5,
        addedBy: 'Rümeysa Ş.',
        ownerId: 'uid-1',
        comment: 'Great flat white.',
        imageUrl: 'https://example.com/p1.jpg',
      );
      final copy = Place.fromMap(place.toMap(), 'p1');
      expect(copy.name, 'Dok Coffee');
      expect(copy.city, 'Delft');
      expect(copy.category, PlaceCategory.cafe);
      expect(copy.rating, 4.5);
      expect(copy.addedBy, 'Rümeysa Ş.');
      expect(copy.ownerId, 'uid-1');
      expect(copy.comment, 'Great flat white.');
      expect(copy.imageUrl, 'https://example.com/p1.jpg');
      expect(place.toMap()['category'], 'cafe');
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
      expect(place.ownerId, '');
      expect(place.imageUrl, isNull);
      expect(place.createdAt, isNull);
    });

    test('mapsUrl round-trips and copyWith can clear links', () {
      const place = Place(
        id: 'p1',
        name: 'Dok Coffee',
        city: 'Delft',
        category: PlaceCategory.cafe,
        rating: 4,
        addedBy: 'A',
        ownerId: 'uid-1',
        imageUrl: 'https://example.com/p.jpg',
        mapsUrl: 'https://maps.app.goo.gl/abc',
      );
      expect(Place.fromMap(place.toMap(), 'p1').mapsUrl, place.mapsUrl);
      expect(Place.fromMap({}, 'x').mapsUrl, isNull);

      final edited = place.copyWith(name: 'Dok', mapsUrl: '', rating: 5);
      expect(edited.name, 'Dok');
      expect(edited.rating, 5);
      expect(edited.mapsUrl, isNull);
      expect(edited.imageUrl, place.imageUrl);
      expect(edited.ownerId, 'uid-1');
      expect(edited.toMap().containsKey('mapsUrl'), isFalse);
    });

    test('rating outside 0-5 is clamped and ints are accepted', () {
      expect(Place.fromMap({'rating': 9}, 'a').rating, 5);
      expect(Place.fromMap({'rating': 3}, 'b').rating, 3.0);
    });

    test('isOwnedBy only matches the owner uid', () {
      final place = Place.fromMap({'ownerId': 'uid-1'}, 'p');
      expect(place.isOwnedBy('uid-1'), isTrue);
      expect(place.isOwnedBy('uid-2'), isFalse);
      expect(place.isOwnedBy(null), isFalse);
      expect(Place.fromMap({}, 'q').isOwnedBy(''), isFalse);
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
