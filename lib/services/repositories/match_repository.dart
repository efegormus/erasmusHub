import '../../models/student.dart';

abstract interface class MatchRepository {
  Stream<List<Student>> watchMatches({
    required String hostUniversity,
    required String department,
  });
}
