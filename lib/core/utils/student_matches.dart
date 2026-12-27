import '../../models/student.dart';
import '../../models/user_profile.dart';
import 'post_permissions.dart';
import 'text_utils.dart';

/// Shown on the card of a student whose own university was chosen.
const kHomeUniversityLabel = 'Home university';

/// One card on Matches: the student and the label next to the name.
typedef StudentMatch = ({Student student, String label});

/// The students who went to, are going to or study at [university].
///
/// The label is the exchange status when [university] is the host university
/// and "Home university" otherwise. Every student is listed once: an exchange
/// at [university] wins over the home university, and a returned exchange wins
/// over a planned one. [ownUid] is left out. A null [department] means all.
List<StudentMatch> matchesFor(
  List<Student> students, {
  required String university,
  String? ownUid,
  String? department,
}) {
  final target = normalizeUniversityName(university);
  if (target.isEmpty) return const [];

  bool isHost(Student s) => normalizeUniversityName(s.hostUniversity) == target;
  int rank(Student s) => !isHost(s)
      ? 0
      : s.status == ExchangeStatus.returned
      ? 2
      : 1;

  final best = <String, Student>{};
  for (final student in students) {
    if (student.id == ownUid) continue;
    if (!isHost(student) &&
        normalizeUniversityName(student.homeUniversity) != target) {
      continue;
    }
    if (department != null &&
        normalizeDepartment(student.department) !=
            normalizeDepartment(department)) {
      continue;
    }
    final current = best[student.id];
    if (current == null || rank(student) > rank(current)) {
      best[student.id] = student;
    }
  }
  return [
    for (final student in best.values)
      (
        student: student,
        label: isHost(student) ? student.status.label : kHomeUniversityLabel,
      ),
  ];
}
