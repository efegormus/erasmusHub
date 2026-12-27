import 'package:erasmus_hub/core/utils/student_matches.dart';
import 'package:erasmus_hub/models/student.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:erasmus_hub/services/firestore_match_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Student _student(
  String id, {
  String host = '',
  String home = '',
  String department = 'Computer Science',
  ExchangeStatus status = ExchangeStatus.planning,
}) => Student(
  id: id,
  name: id,
  homeUniversity: home,
  department: department,
  hostUniversity: host,
  term: '',
  status: status,
);

void main() {
  group('matchesFor', () {
    List<String> labels(List<Student> students, {String? department}) => [
      for (final match in matchesFor(
        students,
        university: 'TU Delft',
        ownUid: 'me',
        department: department,
      ))
        '${match.student.id}: ${match.label}',
    ];

    test('labels host students by status and the others as home', () {
      expect(
        labels([
          _student('going', host: 'TU Delft'),
          _student('back', host: 'TU Delft', status: ExchangeStatus.returned),
          _student('local', home: 'TU Delft'),
          _student('elsewhere', host: 'Lund University', home: 'Koç'),
        ]),
        ['going: Going', 'back: Returned', 'local: Home university'],
      );
    });

    test('the status label wins when home and host are the same', () {
      expect(labels([_student('a', host: 'TU Delft', home: 'TU Delft')]), [
        'a: Going',
      ]);
    });

    test('lists a student once, with the exchange at this university', () {
      expect(
        labels([
          _student('a', host: 'Lund University', home: 'TU Delft'),
          _student('a', host: 'TU Delft', home: 'TU Delft'),
          _student(
            'a',
            host: 'TU Delft',
            home: 'TU Delft',
            status: ExchangeStatus.returned,
          ),
        ]),
        ['a: Returned'],
      );
    });

    test('leaves out the user and other departments', () {
      final students = [
        _student('me', host: 'TU Delft'),
        _student('cs', host: 'TU Delft', department: 'computer science'),
        _student('eco', host: 'TU Delft', department: 'Economics'),
      ];
      expect(labels(students), ['cs: Going', 'eco: Going']);
      expect(labels(students, department: 'Computer Science'), ['cs: Going']);
    });

    test('compares names without Turkish letters', () {
      final matches = matchesFor([
        _student('a', home: 'Sabancı University'),
      ], university: 'Sabanci University');
      expect(matches.single.label, kHomeUniversityLabel);
    });
  });

  group('buildStudents', () {
    const user = {
      'name': 'mehmet eren',
      'email': 'student@mit.edu',
      'homeUniversity': 'MIT',
      'major': 'computer science',
      'status': 'planning',
      'phone': '555',
    };

    test('makes one entry per exchange', () {
      final students = buildStudents(
        {'a': user},
        {
          'a': [
            {
              'hostUniversity': 'TU Delft',
              'term': 'Fall 2024',
              'department': 'Economics',
              'status': 'returned',
            },
            {'hostUniversity': 'Lund University', 'status': 'planning'},
          ],
        },
      );
      expect(students.map((s) => s.hostUniversity), [
        'TU Delft',
        'Lund University',
      ]);
      expect(students.map((s) => s.status), [
        ExchangeStatus.returned,
        ExchangeStatus.planning,
      ]);
      // The major is used when the exchange has no department.
      expect(students.map((s) => s.department), [
        'Economics',
        'Computer Science',
      ]);
      expect(students.first.name, 'Mehmet Eren');
      expect(students.first.homeUniversity, 'MIT');
    });

    test('lists a student without posts or exchanges, without contacts', () {
      final student = buildStudents({'a': user}, {}).single;
      expect(student.hostUniversity, '');
      expect(student.homeUniversity, 'MIT');
      expect(student.status, ExchangeStatus.planning);
      expect(student.hasContacts, isFalse);
      expect(student.toMap().values, isNot(contains('student@mit.edu')));
    });

    test('skips unnamed users and survives wrong field types', () {
      final students = buildStudents(
        {
          'a': {'name': 'ada', 'major': 4, 'homeUniversity': true},
          'b': {'email': 'student@mit.edu'},
        },
        {
          'a': [
            {'hostUniversity': 'TU Delft', 'department': 7},
          ],
          'deleted': [
            {'hostUniversity': 'TU Delft'},
          ],
        },
      );
      expect(students.single.id, 'a');
      expect(students.single.department, '');
      expect(students.single.status, ExchangeStatus.returned);
    });
  });
}
