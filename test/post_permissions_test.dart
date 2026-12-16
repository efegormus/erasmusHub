import 'package:erasmus_hub/core/utils/post_permissions.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

ExchangeExperience _experience(String host, ExchangeStatus status) =>
    ExchangeExperience(
      id: host,
      hostUniversity: host,
      city: 'City',
      country: 'Country',
      program: ExchangeProgram.erasmus,
      term: 'Fall 2026',
      department: 'Computer Science',
      status: status,
    );

const _student = UserProfile(
  id: 'u1',
  name: 'Ada Student',
  email: 'ada@sabanciuniv.edu',
  homeUniversity: 'Sabancı University',
  major: 'Computer Science',
  status: ExchangeStatus.planning,
);

University _university(String id, String name) =>
    University(id: id, name: name, city: 'City', country: 'Country');

void main() {
  group('canPostAbout', () {
    test('home university matches', () {
      expect(canPostAbout(_student, 'Sabancı University'), isTrue);
    });

    test('going (planning) exchange matches', () {
      final profile = _student.copyWith(
        experiences: [_experience('TU Delft', ExchangeStatus.planning)],
      );
      expect(canPostAbout(profile, 'TU Delft'), isTrue);
    });

    test('returned exchange matches', () {
      final profile = _student.copyWith(
        experiences: [
          _experience('Uppsala University', ExchangeStatus.returned),
        ],
      );
      expect(canPostAbout(profile, 'Uppsala University'), isTrue);
    });

    test('another university does not match', () {
      final profile = _student.copyWith(
        experiences: [_experience('TU Delft', ExchangeStatus.planning)],
      );
      expect(canPostAbout(profile, 'University of Vienna'), isFalse);
    });

    test('names are compared after trim and lower case', () {
      final profile = _student.copyWith(
        experiences: [_experience('  TU Delft ', ExchangeStatus.returned)],
      );
      expect(canPostAbout(profile, 'tu delft'), isTrue);
      expect(canPostAbout(profile, ' SABANCI UNIVERSITY '), isFalse);
      expect(canPostAbout(profile, 'sabancı university  '), isTrue);
    });

    test('no profile or an empty name never matches', () {
      expect(canPostAbout(null, 'Sabancı University'), isFalse);
      expect(canPostAbout(_student.copyWith(), '   '), isFalse);
    });
  });

  test('postableUniversities keeps only the allowed ones in order', () {
    final profile = _student.copyWith(
      experiences: [
        _experience('Uppsala University', ExchangeStatus.returned),
        _experience('TU Delft', ExchangeStatus.planning),
      ],
    );
    final universities = [
      _university('vienna', 'University of Vienna'),
      _university('tu-delft', 'TU Delft'),
      _university('sabanci', 'Sabancı University'),
      _university('uppsala', 'Uppsala University'),
    ];
    expect(postableUniversities(profile, universities).map((u) => u.id), [
      'tu-delft',
      'sabanci',
      'uppsala',
    ]);
    expect(postableUniversities(null, universities), isEmpty);
  });
}
