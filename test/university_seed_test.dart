import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/services/firestore_university_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/seed_universities.dart';

void main() {
  test('seed names and IDs are unique', () {
    final names = seedUniversities.map((u) => University.normalizeName(u.name));
    expect(names.toSet(), hasLength(seedUniversities.length));
    expect(seedUniversities.map((u) => u.id).toSet(), hasLength(names.length));
  });

  test('every seed has a name, city and country', () {
    for (final u in seedUniversities) {
      expect([u.name, u.city, u.country], everyElement(isNotEmpty));
    }
  });

  test('new seeds use the same ID the app would give them', () {
    // The first eight keep the short IDs the post screens already use.
    for (final u in seedUniversities.skip(8)) {
      expect(u.id, FirestoreUniversityRepository.slugFor(u.name));
    }
  });
}
