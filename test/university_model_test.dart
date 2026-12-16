import 'package:erasmus_hub/models/university.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('University round trips through toMap and fromMap', () {
    const university = University(
      id: 'tu-delft',
      name: 'TU Delft',
      city: 'Delft',
      country: 'Netherlands',
      imageUrl: 'https://example.com/delft.jpg',
    );
    final map = university.toMap();
    expect(map['name_lower'], 'tu delft');

    final back = University.fromMap(map, 'tu-delft');
    expect(back.id, 'tu-delft');
    expect(back.name, 'TU Delft');
    expect(back.city, 'Delft');
    expect(back.country, 'Netherlands');
    expect(back.imageUrl, 'https://example.com/delft.jpg');
  });

  test('University.fromMap tolerates missing and wrongly typed fields', () {
    final university = University.fromMap({'name': 42, 'imageUrl': ''}, 'x');
    expect(university.id, 'x');
    expect(university.name, '');
    expect(university.city, '');
    expect(university.imageUrl, isNull);
  });

  test('toMap leaves out a missing image', () {
    const university = University(
      id: 'lund',
      name: 'Lund University',
      city: 'Lund',
      country: 'Sweden',
    );
    expect(university.toMap().containsKey('imageUrl'), isFalse);
  });

  test('approved and createdBy round trip', () {
    const pending = University(
      id: 'graz',
      name: 'University of Graz',
      city: 'Graz',
      country: 'Austria',
      approved: false,
      createdBy: 'u1',
    );
    final map = pending.toMap();
    expect(map['approved'], isFalse);
    expect(map['createdBy'], 'u1');
    final back = University.fromMap(map, 'graz');
    expect(back.approved, isFalse);
    expect(back.createdBy, 'u1');
  });

  test('a document without approved (old seed) counts as approved', () {
    final old = University.fromMap({'name': 'Lund University'}, 'lund');
    expect(old.approved, isTrue);
    expect(old.createdBy, isNull);
    expect(old.isVisibleTo('anyone'), isTrue);
  });

  test('a pending university is visible only to its creator', () {
    final pending = University.fromMap({
      'name': 'University of Graz',
      'approved': false,
      'createdBy': 'u1',
    }, 'graz');
    expect(pending.isVisibleTo('u1'), isTrue);
    expect(pending.isVisibleTo('u2'), isFalse);
    expect(pending.isVisibleTo(null), isFalse);
    // Without a creator nobody matches, not even a signed-out user.
    final orphan = University.fromMap({'approved': false}, 'x');
    expect(orphan.isVisibleTo(null), isFalse);
  });

  test('normalizeName ignores case and extra spaces', () {
    expect(University.normalizeName('  TU   Delft '), 'tu delft');
  });
}
