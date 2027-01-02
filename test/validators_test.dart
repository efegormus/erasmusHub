import 'package:erasmus_hub/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Required rejects missing and whitespace-only input', () {
    for (final value in [null, '', '   ']) {
      expect(Validators.required(value), isNotNull);
    }
    expect(Validators.required(' Efe '), isNull);
  });
  test('Full name allows at most 100 characters without outer spaces', () {
    expect(Validators.fullName('  '), isNotNull);
    expect(Validators.fullName('A' * 100), isNull);
    expect(Validators.fullName('  ${'A' * 100}  '), isNull);
    expect(Validators.fullName('A' * 101), 'Use at most 100 characters.');
  });
  test('Minimum length handles boundaries without trimming passwords', () {
    final validate = Validators.minLength(8);
    expect(validate(null), isNotNull);
    expect(validate('1234567'), isNotNull);
    expect(validate('12345678'), isNull);
    expect(validate(' 123456 '), isNull);
    expect(() => Validators.minLength(-1), throwsArgumentError);
  });
  test('University email accepts academic domains and subdomains', () {
    for (final email in [
      'student@mit.edu',
      ' EFE@SABANCIUNIV.EDU ',
      'student@ogr.university.edu.tr',
    ]) {
      expect(Validators.universityEmail(email), isNull, reason: email);
    }
  });
  test(
    'University email rejects malformed addresses and suffix lookalikes',
    () {
      for (final email in [
        null,
        '',
        ' ',
        'student@gmail.com',
        'student@ox.ac.uk',
        'student@university.edu.au',
        'student@edu.tr',
        'student@university.edu.evil.com',
        'student@@mit.edu',
        'student name@mit.edu',
        '.student@mit.edu',
        'a..b@mit.edu',
        'student@-mit.edu',
        'student@mit..edu',
        'student@mit.edu.',
      ]) {
        expect(Validators.universityEmail(email), isNotNull, reason: email);
      }
    },
  );

  test('Department accepts English letters and rejects Turkish letters', () {
    for (final value in [
      'Computer Science',
      'industrial engineering',
      'Electrical & Electronics Eng.',
      'Math (Applied)',
    ]) {
      expect(Validators.department(value), isNull, reason: value);
    }
    for (final value in ['İşletme', 'Bilgisayar Mühendisliği', 'Çevre', 'ığ']) {
      expect(Validators.department(value), isNotNull, reason: value);
    }
    expect(Validators.department('  '), isNotNull);
    expect(Validators.department(null), isNotNull);
  });

  test('Optional department allows empty but not Turkish letters', () {
    expect(Validators.optionalDepartment(null), isNull);
    expect(Validators.optionalDepartment('  '), isNull);
    expect(Validators.optionalDepartment('Economics'), isNull);
    expect(Validators.optionalDepartment('Ekonomi Şirket'), isNotNull);
  });
}
