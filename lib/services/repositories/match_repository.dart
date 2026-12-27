import '../../models/student.dart';

abstract interface class MatchRepository {
  /// Every student with one entry per exchange. A student without an exchange
  /// has one entry with an empty host university.
  /// SDK errors must remain stream errors.
  Stream<List<Student>> watchStudents();
}
