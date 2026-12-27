import 'dart:async';

import '../fixtures/university_data.dart';

import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/services/firestore_university_repository.dart';
import 'package:erasmus_hub/services/repositories/university_repository.dart';

/// In-memory UniversityRepository that filters like the Firestore one
/// (name prefix + exact country, ordered by name). No Firebase needed.
///
/// [hold] keeps watch streams silent (loading state), [watchError] makes them
/// fail (error state) and [createError] makes createUniversity fail.
class FakeUniversityRepository implements UniversityRepository {
  FakeUniversityRepository([List<University> initial = const []])
    : universities = List.of(initial);

  /// The eight placeholder universities the other screens' tests rely on,
  /// kept in their original order (those tests tap the first cards).
  factory FakeUniversityRepository.withPlaceholders() =>
      FakeUniversityRepository(placeholderUniversities)..sortByName = false;

  final List<University> universities;
  bool hold = false;

  /// Firestore orders by name_lower; false keeps the list order instead.
  bool sortByName = true;
  Object? watchError;
  Object? createError;

  /// Makes getUniversity fail (detail error state).
  Object? getError;

  /// Set to hold getUniversity until the completer finishes (loading state).
  Completer<void>? getGate;
  final List<({String prefix, String? country})> watchCalls = [];
  final _changes = StreamController<void>.broadcast();

  /// Fails the open watch streams and every new one, like a lost connection.
  void failWatchers(Object error) {
    watchError = error;
    _changes.addError(error);
  }

  List<University> _filter(String prefix, String? country) {
    final p = University.normalizeName(prefix);
    final result = universities
        .where(
          (u) =>
              (country == null || u.country == country) &&
              University.normalizeName(u.name).startsWith(p),
        )
        .toList();
    if (sortByName) {
      result.sort(
        (a, b) =>
            University.normalizeName(a.name)
                .compareTo(University.normalizeName(b.name)),
      );
    }
    return result;
  }

  @override
  Stream<List<University>> watchUniversities({
    String prefix = '',
    String? country,
  }) {
    watchCalls.add((prefix: prefix, country: country));
    return Stream.multi((listener) {
      if (hold) return;
      final error = watchError;
      if (error != null) {
        listener.addError(error);
        return;
      }
      listener.add(_filter(prefix, country));
      final sub = _changes.stream.listen(
        (_) => listener.add(_filter(prefix, country)),
        onError: listener.addError,
      );
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<University?> getUniversity(String id) async {
    await getGate?.future;
    final error = getError;
    if (error != null) throw error;
    for (final u in universities) {
      if (u.id == id) return u;
    }
    return null;
  }

  @override
  Future<String> createUniversity(
    University university, {
    required String createdBy,
  }) async {
    final error = createError;
    if (error != null) throw error;
    final id = FirestoreUniversityRepository.slugFor(university.name);
    final name = University.normalizeName(university.name);
    for (final u in universities) {
      if (u.id == id || University.normalizeName(u.name) == name) {
        throw DuplicateUniversityException(u.name, pending: !u.approved);
      }
    }
    universities.add(
      University(
        id: id,
        name: university.name,
        city: university.city,
        country: university.country,
        imageUrl: university.imageUrl,
        approved: false,
        createdBy: createdBy,
      ),
    );
    _changes.add(null);
    return id;
  }
}
