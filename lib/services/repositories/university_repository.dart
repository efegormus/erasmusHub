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

  /// Saves a new university and returns its ID. It is always stored as not
  /// approved, with [createdBy] (the signed-in UID) as its creator; the
  /// security rules reject anything else.
  /// Throws [DuplicateUniversityException] if the name is already taken. Needs
  /// the server, so it fails without a connection.
  Future<String> createUniversity(
    University university, {
    required String createdBy,
  });
}

/// Thrown by [UniversityRepository.createUniversity] for a name that exists.
class DuplicateUniversityException implements Exception {
  const DuplicateUniversityException(this.name, {this.pending = false});
  final String name;

  /// The existing university still waits for approval, so the user may not
  /// see it in the list.
  final bool pending;

  @override
  String toString() => 'DuplicateUniversityException: $name';
}
