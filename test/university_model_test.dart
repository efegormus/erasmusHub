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

  test('normalizeName ignores case and extra spaces', () {
    expect(University.normalizeName('  TU   Delft '), 'tu delft');
  });
}
