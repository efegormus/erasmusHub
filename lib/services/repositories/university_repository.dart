import '../../models/university.dart';

abstract interface class UniversityRepository {
  /// Universities ordered by name. [prefix] matches the start of the name
  /// (case-insensitive); [country] keeps only that country. Errors stay
  /// stream errors, they never become an empty list.
  Stream<List<University>> watchUniversities({
    String prefix = '',
    String? country,
  });

  /// Null when the document does not exist.
  Future<University?> getUniversity(String id);

  /// Saves a new university and returns its ID.
  /// Throws [DuplicateUniversityException] if the name is already taken.
  Future<String> createUniversity(University university);
}

/// Thrown by [UniversityRepository.createUniversity] for a name that exists.
class DuplicateUniversityException implements Exception {
  const DuplicateUniversityException(this.name);
  final String name;

  @override
  String toString() => 'DuplicateUniversityException: $name';
}
